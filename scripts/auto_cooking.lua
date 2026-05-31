local function MakeControllerAutoCooking(deps)
local G = deps.G
local SafeRawGet = deps.SafeRawGet
local SafePCall = deps.SafePCall
local IsValidEntity = deps.IsValidEntity
local Text = deps.Text
local SayControllerTip = deps.SayControllerTip
local IsControllerBuildControl = deps.IsControllerBuildControl
local IsActualRightShoulderPressed = deps.IsActualRightShoulderPressed

local CONTROLLER_AUTO_COOKING_THREAD_ID = "aq_controller_compat_auto_cooking_thread"
local CONTROLLER_AUTO_COOKING_RANGE = 6
local CONTROLLER_AUTO_COOKING_AUTO_CLOSE_RANGE = 4
local CONTROLLER_AUTO_COOKING_MAX_HARVEST_DIST = 15
local CONTROLLER_AUTO_COOKING_SLEEP = (G.FRAMES or 1 / 30) * 3
local CONTROLLER_AUTO_COOKING_COOKPOT_DIVISOR = 2
local CONTROLLER_AUTO_COOKING_MUST_TAGS = {"stewer"}
local CONTROLLER_AUTO_COOKING_CANT_TAGS = {"INLIMBO", "burnt"}
local CONTROLLER_AUTO_COOKING_NO_MASTERCHEF_CANT_TAGS = {"INLIMBO", "burnt", "mastercookware"}
local CONTROLLER_AUTO_COOKING_COOKING = "cooking"
local CONTROLLER_AUTO_COOKING_SEASONING = "seasoning"

local controller_auto_cooking_thread = nil
local controller_auto_cooking_last_recipe = nil
local controller_auto_cooking_last_recipe_type = nil
local controller_auto_cooking_harvesting_list = {}
local controller_auto_cooking_harvesting_cookware = nil
local controller_auto_cooking_should_harvest = true
local controller_auto_cooking_ismasterchef = false

local controller_auto_cooking_supported_cookwares =
{
    cookpot = true,
    portablecookpot = true,
    portablespicer = true,
    archive_cookpot = true,
    deluxpot = true,
    medal_cookpot = true,
}

local controller_auto_cooking_cookware_morphs =
{
    cookpot =
    {
        portablecookpot = true,
        deluxpot = true,
        archive_cookpot = true,
        medal_cookpot = true,
    },
    portablecookpot =
    {
        medal_cookpot = true,
    },
}

do
    local external_cookwares = SafeRawGet(G, "AUTO_COOKING_COOKWARES")
    if external_cookwares ~= nil then
        for base, morphs in pairs(external_cookwares) do
            controller_auto_cooking_cookware_morphs[base] = controller_auto_cooking_cookware_morphs[base] or {}
            for prefab in pairs(morphs) do
                controller_auto_cooking_supported_cookwares[prefab] = true
                controller_auto_cooking_cookware_morphs[base][prefab] = true
            end
        end
    end
end

local controller_auto_cooking_cooking = nil
SafePCall(function()
    controller_auto_cooking_cooking = require("cooking")
end)

local function ControllerAutoCookingSleep(time)
    if G.Sleep ~= nil then
        G.Sleep(time or CONTROLLER_AUTO_COOKING_SLEEP)
    end
end

local function ControllerAutoCookingIsCookwareMorph(base, prefab)
    if base == prefab then
        return true
    end

    local morphs = controller_auto_cooking_cookware_morphs[base]
    return morphs ~= nil and morphs[prefab] == true
end

local function ControllerAutoCookingTableContains(t, value)
    if t == nil then
        return false
    end

    for _, v in ipairs(t) do
        if v == value then
            return true
        end
    end

    return false
end

local function ControllerAutoCookingRemoveArrayValue(t, value)
    if t == nil then
        return
    end

    for i = #t, 1, -1 do
        if t[i] == value then
            table.remove(t, i)
        end
    end
end

local function ControllerAutoCookingIsCookingIngredient(item)
    return item ~= nil
        and item.prefab ~= nil
        and controller_auto_cooking_cooking ~= nil
        and controller_auto_cooking_cooking.IsCookingIngredient ~= nil
        and controller_auto_cooking_cooking.IsCookingIngredient(item.prefab)
end

local function ControllerAutoCookingGetClosestTarget(inst, ents, test_fn)
    if inst == nil or inst.Transform == nil or ents == nil then
        return nil
    end

    local x, y, z = inst.Transform:GetWorldPosition()
    local best_dist_sq = nil
    local best_target = nil
    for _, ent in ipairs(ents) do
        if test_fn == nil or test_fn(ent) then
            local dist_sq = ent:GetDistanceSqToPoint(x, y, z)
            if best_dist_sq == nil or dist_sq < best_dist_sq then
                best_dist_sq = dist_sq
                best_target = ent
            end
        end
    end
    return best_target
end

local function ControllerAutoCookingGetOpenContainers(inst)
    if inst == nil then
        return {}
    end

    if inst.components ~= nil and inst.components.inventory ~= nil then
        return inst.components.inventory.opencontainers or {}
    end

    local containers = {}
    local hud = inst.HUD
    local controls = hud ~= nil and hud.controls or nil
    if controls ~= nil and controls.containers ~= nil then
        for container, widget in pairs(controls.containers) do
            if widget ~= nil
                and widget.inst ~= nil
                and widget.inst.entity ~= nil
                and widget.inst.entity:IsVisible()
                and widget.isopen
                and container ~= nil
                and container.IsValid ~= nil
                and container:IsValid() then

                containers[container] = true
            end
        end
    end

    local inventory = inst.replica ~= nil and inst.replica.inventory or nil
    local overflow = inventory ~= nil and inventory:GetOverflowContainer() or nil
    if overflow ~= nil and overflow.inst ~= nil then
        containers[overflow.inst] = true
    end

    return containers
end

local function ControllerAutoCookingCanHarvest(target)
    return controller_auto_cooking_should_harvest
        and target ~= nil
        and target.HasTag ~= nil
        and target:HasTag("donecooking")
end

local function ControllerAutoCookingCanRummage(target)
    return target ~= nil
        and target.replica ~= nil
        and target.replica.container ~= nil
        and target.replica.container.CanBeOpened ~= nil
        and target.replica.container:CanBeOpened()
end

local function ControllerAutoCookingWait(inst, act)
    repeat
        ControllerAutoCookingSleep()
    until inst == nil
        or not inst:IsValid()
        or not ((inst.sg ~= nil and inst.sg:HasStateTag("moving")) or inst:HasTag("moving"))
        and (act == nil
            or act.action ~= G.ACTIONS.RUMMAGE
            or inst:HasTag("idle") and inst.components ~= nil and inst.components.playercontroller ~= nil and not inst.components.playercontroller:IsDoingOrWorking())
end

local function ControllerAutoCookingSendLeftClickAction(inst, act, target)
    if inst == nil or act == nil or inst.components == nil or inst.components.playercontroller == nil then
        return
    end

    local playercontroller = inst.components.playercontroller
    if playercontroller.ismastersim then
        if inst.components.combat ~= nil then
            inst.components.combat:SetTarget(nil)
        end
        playercontroller:DoAction(act)
        return
    end

    local pos = act:GetActionPoint() or inst:GetPosition()
    local function send()
        if G.SendRPCToServer ~= nil and G.RPC ~= nil then
            G.SendRPCToServer(G.RPC.LeftClick, act.action.code, pos.x, pos.z, target, true)
        end
    end

    if playercontroller.CanLocomote ~= nil and playercontroller:CanLocomote() then
        act.preview_cb = send
        playercontroller:DoAction(act)
    else
        send()
    end
end

local function ControllerAutoCookingSendActionAndWait(inst, act, target)
    ControllerAutoCookingSendLeftClickAction(inst, act, target)
    ControllerAutoCookingWait(inst, act)
end

local function ControllerAutoCookingFormatItemsAmount(items)
    local itemlist = {}
    for _, item in ipairs(items or {}) do
        if item ~= nil and item.prefab ~= nil then
            itemlist[item.prefab] = (itemlist[item.prefab] or 0) + 1
        end
    end
    return itemlist
end

local function ControllerAutoCookingGetDefaultCheckingContainers(inst, inv_only)
    local inventory = inst ~= nil and inst.replica ~= nil and inst.replica.inventory or nil
    if inventory == nil then
        return {}
    end

    local containers = {}
    local active_item = inventory:GetActiveItem()
    if active_item ~= nil then
        table.insert(containers, active_item)
    end
    table.insert(containers, inventory)
    if inv_only then
        local overflow = inventory:GetOverflowContainer()
        if overflow ~= nil then
            table.insert(containers, overflow)
        end
    else
        for container in pairs(ControllerAutoCookingGetOpenContainers(inst)) do
            if not controller_auto_cooking_supported_cookwares[container.prefab] then
                local container_replica = container.replica ~= nil and container.replica.container or nil
                if container_replica ~= nil then
                    table.insert(containers, container_replica)
                end
            end
        end
    end
    return containers
end

local function ControllerAutoCookingHaveEnoughItems(inst, items, containers)
    local required_items = ControllerAutoCookingFormatItemsAmount(items)
    containers = containers or ControllerAutoCookingGetDefaultCheckingContainers(inst)

    local item_amount = {}
    for prefab in pairs(required_items) do
        item_amount[prefab] = 0
    end

    local function try_add(item)
        local prefab = item ~= nil and item.prefab or nil
        if prefab ~= nil and required_items[prefab] ~= nil then
            local stackable = item.replica ~= nil and item.replica.stackable or nil
            item_amount[prefab] = item_amount[prefab] + (stackable ~= nil and stackable.StackSize ~= nil and stackable:StackSize() or 1)
        end
    end

    for _, container in ipairs(containers) do
        if type(container) == "table" then
            if container.prefab ~= nil then
                try_add(container)
            end
            if container.GetItems ~= nil then
                for _, item in pairs(container:GetItems()) do
                    try_add(item)
                end
            end
        end
    end

    for prefab, amount in pairs(required_items) do
        if (item_amount[prefab] or 0) < amount then
            return false
        end
    end
    return true
end

local function ControllerAutoCookingGetItemSlot(inst, item)
    local item_valid = item ~= nil
        and item.IsValid ~= nil
        and item:IsValid()
        and item.replica ~= nil
        and item.replica.inventoryitem ~= nil
        and item.replica.inventoryitem:IsHeldBy(inst)

    local final_container, final_slot = nil, nil
    for _, container in ipairs(ControllerAutoCookingGetDefaultCheckingContainers(inst)) do
        if type(container) == "table" and container.GetItems ~= nil then
            for slot, inv_item in pairs(container:GetItems()) do
                if item_valid and inv_item == item or not item_valid and item ~= nil and inv_item.prefab == item.prefab then
                    return container, slot
                elseif final_container == nil and item ~= nil and inv_item.prefab == item.prefab then
                    final_container, final_slot = container, slot
                end
            end
        end
    end
    return final_container, final_slot
end

local function ControllerAutoCookingTakeOutItemsInCookware(inst, cookware)
    local container = cookware ~= nil and cookware.replica ~= nil and cookware.replica.container or nil
    if container == nil then
        return false
    end

    while cookware:IsValid() and not container:IsEmpty() do
        for i = 1, container:GetNumSlots() do
            if container:GetItemInSlot(i) ~= nil and G.SendRPCToServer ~= nil and G.RPC ~= nil then
                local inventory = inst.replica ~= nil and inst.replica.inventory or nil
                if inventory ~= nil and inventory:IsFull() then
                    local backpack = inventory:GetOverflowContainer()
                    if backpack ~= nil and not backpack:IsFull() then
                        G.SendRPCToServer(G.RPC.MoveItemFromAllOfSlot, i, cookware, backpack.inst)
                    else
                        SayControllerTip(inst, "autocook_no_space", "自动做饭：背包已满，无法清空锅", 1.0)
                        return false
                    end
                else
                    G.SendRPCToServer(G.RPC.MoveItemFromAllOfSlot, i, cookware)
                end
            end
        end
        ControllerAutoCookingSleep()
    end
    return true
end

local function StopControllerAutoCooking(pc_or_inst, reason, silent)
    if controller_auto_cooking_thread == nil then
        return false
    end

    if controller_auto_cooking_thread.SetList ~= nil then
        controller_auto_cooking_thread:SetList(nil)
    end
    controller_auto_cooking_thread = nil
    controller_auto_cooking_harvesting_cookware = nil

    local inst = pc_or_inst ~= nil and pc_or_inst.inst or pc_or_inst
    if not silent then
        SayControllerTip(inst, reason or "autocook_stop", Text(reason or "autocook_stop"), 0.5)
    end
    return true
end

local function ControllerAutoCookingGetHarvestTarget(inst)
    for i = #controller_auto_cooking_harvesting_list, 1, -1 do
        local cookware = controller_auto_cooking_harvesting_list[i]
        if not (IsValidEntity(cookware)
            and not ControllerAutoCookingCanRummage(cookware)
            and inst ~= nil
            and inst.IsNear ~= nil
            and inst:IsNear(cookware, CONTROLLER_AUTO_COOKING_MAX_HARVEST_DIST)) then

            table.remove(controller_auto_cooking_harvesting_list, i)
        end
    end

    local harvestable_cookwares = {}
    for _, cookware in ipairs(controller_auto_cooking_harvesting_list) do
        if ControllerAutoCookingCanHarvest(cookware) then
            table.insert(harvestable_cookwares, cookware)
        end
    end

    if #harvestable_cookwares > 0 then
        return ControllerAutoCookingGetClosestTarget(inst, harvestable_cookwares), true
    end
    return controller_auto_cooking_harvesting_list[1]
end

local function ControllerAutoCookingDoHarvest(inst, target, single)
    if target == nil or G.BufferedAction == nil or G.ACTIONS == nil then
        return
    end

    local act = G.BufferedAction(inst, target, G.ACTIONS.HARVEST)
    if single then
        ControllerAutoCookingSendLeftClickAction(inst, act, target)
    else
        repeat
            ControllerAutoCookingSendActionAndWait(inst, act, target)
        until not ControllerAutoCookingCanHarvest(target)
        ControllerAutoCookingRemoveArrayValue(controller_auto_cooking_harvesting_list, target)
    end
end

local function ControllerAutoCookingDoRummage(inst, target)
    if target == nil or G.BufferedAction == nil or G.ACTIONS == nil then
        return
    end

    local act = G.BufferedAction(inst, target, G.ACTIONS.RUMMAGE)
    while target:IsValid()
        and target.replica ~= nil
        and target.replica.container ~= nil
        and not target.replica.container:IsOpenedBy(inst) do

        ControllerAutoCookingSendActionAndWait(inst, act, target)
    end
    ControllerAutoCookingRemoveArrayValue(controller_auto_cooking_harvesting_list, target)
end

local function ControllerAutoCookingTryWalkTo(inst, target)
    if target ~= nil and inst ~= nil and target.IsNear ~= nil and not target:IsNear(inst, 2) and G.BufferedAction ~= nil and G.ACTIONS ~= nil then
        local pos = target:GetPosition()
        local act = G.BufferedAction(inst, target, G.ACTIONS.WALKTO, nil, pos)
        if not inst:HasTag("moving") and inst:HasTag("idle") then
            ControllerAutoCookingSendLeftClickAction(inst, act)
            if inst.DoTaskInTime ~= nil then
                inst:DoTaskInTime(0, function()
                    ControllerAutoCookingSendLeftClickAction(inst, act, target)
                end)
            end
        end
    end
end

local function ControllerAutoCookingFindEndlessTarget(inst)
    return controller_auto_cooking_supported_cookwares[inst.prefab] and ControllerAutoCookingCanHarvest(inst)
end

local function ControllerAutoCookingHarvestOnly(inst, endless)
    local function harvest_thread()
        while inst ~= nil and inst:IsValid() do
            if endless then
                local target = G.TheSim ~= nil and G.TheSim:FindEntities(inst:GetPosition().x, 0, inst:GetPosition().z, CONTROLLER_AUTO_COOKING_RANGE, CONTROLLER_AUTO_COOKING_MUST_TAGS, CONTROLLER_AUTO_COOKING_CANT_TAGS) or nil
                target = target ~= nil and ControllerAutoCookingGetClosestTarget(inst, target, ControllerAutoCookingFindEndlessTarget) or nil
                if target ~= nil then
                    ControllerAutoCookingDoHarvest(inst, target)
                else
                    ControllerAutoCookingSleep()
                end
            else
                local target, can_harvest = ControllerAutoCookingGetHarvestTarget(inst)
                if target == nil then
                    break
                end
                if can_harvest then
                    ControllerAutoCookingDoHarvest(inst, target)
                else
                    ControllerAutoCookingTryWalkTo(inst, target)
                    ControllerAutoCookingSleep()
                end
            end
        end
        StopControllerAutoCooking(inst, "autocook_stop", true)
    end

    SayControllerTip(inst, endless and "autocook_harvest_endless" or "autocook_harvest", Text(endless and "autocook_harvest_endless" or "autocook_harvest"), 0.8)
    controller_auto_cooking_should_harvest = true

    if controller_auto_cooking_thread ~= nil then
        harvest_thread()
    elseif inst ~= nil and inst.StartThread ~= nil then
        controller_auto_cooking_thread = inst:StartThread(harvest_thread)
    elseif G.StartThread ~= nil then
        controller_auto_cooking_thread = G.StartThread(harvest_thread, CONTROLLER_AUTO_COOKING_THREAD_ID)
    end
end

local function ControllerAutoCookingDoButtonFn(inst, cookware, single)
    local container = cookware ~= nil and cookware.replica ~= nil and cookware.replica.container or nil
    local buttoninfo = container ~= nil and container.widget ~= nil and container.widget.buttoninfo or nil
    if buttoninfo == nil or buttoninfo.fn == nil then
        return
    end

    if single then
        buttoninfo.fn(cookware, inst)
        return
    end

    while cookware:IsValid() and container:IsOpenedBy(inst) do
        buttoninfo.fn(cookware, inst)
        ControllerAutoCookingSleep()
    end

    while cookware:IsValid() and container:CanBeOpened() do
        ControllerAutoCookingSleep()
    end

    if not ControllerAutoCookingTableContains(controller_auto_cooking_harvesting_list, cookware) then
        table.insert(controller_auto_cooking_harvesting_list, cookware)
    end
end

local function ControllerAutoCookingShouldKeepHarvestTarget()
    return controller_auto_cooking_harvesting_cookware ~= nil
        and controller_auto_cooking_harvesting_cookware:IsValid()
        and ControllerAutoCookingCanHarvest(controller_auto_cooking_harvesting_cookware)
end

local function ControllerAutoCookingTryHarvestWhenFilling(inst, cookware, cookwares)
    if not controller_auto_cooking_should_harvest then
        return
    end

    local harvest_cookware = nil
    if ControllerAutoCookingShouldKeepHarvestTarget()
        and controller_auto_cooking_harvesting_cookware:IsNear(cookware, CONTROLLER_AUTO_COOKING_AUTO_CLOSE_RANGE) then

        harvest_cookware = controller_auto_cooking_harvesting_cookware
    else
        harvest_cookware = ControllerAutoCookingGetClosestTarget(inst, cookwares, function(target)
            return target ~= cookware and (ControllerAutoCookingCanHarvest(target) or ControllerAutoCookingCanRummage(target))
        end)
    end

    if harvest_cookware ~= nil then
        controller_auto_cooking_harvesting_cookware = harvest_cookware
        ControllerAutoCookingDoHarvest(inst, harvest_cookware, true)
    end
end

local function ControllerAutoCookingDoFillUpAndCook(inst, cookware, items, cookwares)
    local container = cookware ~= nil and cookware.replica ~= nil and cookware.replica.container or nil
    if container == nil then
        return
    end

    repeat
        for i, item in ipairs(items) do
            ControllerAutoCookingTryHarvestWhenFilling(inst, cookware, cookwares)

            local source_container, slot = ControllerAutoCookingGetItemSlot(inst, item)
            if source_container ~= nil and slot ~= nil then
                if ControllerAutoCookingIsCookwareMorph("portablespicer", cookware.prefab) then
                    source_container:MoveItemFromAllOfSlot(slot, cookware)
                    ControllerAutoCookingSleep()
                elseif not container:GetItemInSlot(i) then
                    repeat
                        source_container:MoveItemFromAllOfSlot(slot, cookware)
                        ControllerAutoCookingSleep()
                    until not cookware:IsValid() or container:GetItemInSlot(i) ~= nil
                else
                    ControllerAutoCookingSleep()
                end
            else
                ControllerAutoCookingSleep()
            end
        end
    until not cookware:IsValid()
        or not container:IsOpenedBy(inst)
        or ControllerAutoCookingHaveEnoughItems(inst, items, {container})

    ControllerAutoCookingDoButtonFn(inst, cookware)

    if ControllerAutoCookingShouldKeepHarvestTarget() then
        ControllerAutoCookingDoHarvest(inst, controller_auto_cooking_harvesting_cookware)
    end
    controller_auto_cooking_harvesting_cookware = nil
end

local function ControllerAutoCookingGetClosestValidCookware(inst, cookwares, actioncheck, container, cant_cookwares)
    return ControllerAutoCookingGetClosestTarget(inst, cookwares, function(target)
        return not (container ~= nil and not container:IsNear(target, CONTROLLER_AUTO_COOKING_AUTO_CLOSE_RANGE)
            or actioncheck and not (ControllerAutoCookingCanHarvest(target) or ControllerAutoCookingCanRummage(target))
            or cant_cookwares ~= nil and ControllerAutoCookingTableContains(cant_cookwares, target))
    end)
end

local function ControllerAutoCookingAutoCooking(inst, items, cookwares)
    local function cooking_thread()
        while inst ~= nil and inst:IsValid() do
            local cookware = nil
            for container in pairs(ControllerAutoCookingGetOpenContainers(inst)) do
                local container_replica = container.replica ~= nil and container.replica.container or nil
                if container_replica ~= nil and container_replica.type == "cooker" then
                    if ControllerAutoCookingHaveEnoughItems(inst, items, {container_replica}) then
                        ControllerAutoCookingDoButtonFn(inst, container)
                    else
                        cookware = container
                    end
                    break
                end
            end

            local opened_container = nil
            if not ControllerAutoCookingHaveEnoughItems(inst, items, ControllerAutoCookingGetDefaultCheckingContainers(inst, true)) then
                for container in pairs(ControllerAutoCookingGetOpenContainers(inst)) do
                    local container_replica = container.replica ~= nil and container.replica.container or nil
                    if container_replica ~= nil and container_replica.type == "chest" then
                        local checking_containers = ControllerAutoCookingGetDefaultCheckingContainers(inst, true)
                        table.insert(checking_containers, container_replica)
                        if ControllerAutoCookingHaveEnoughItems(inst, items, checking_containers) then
                            opened_container = container
                            break
                        end
                    end
                end
                if opened_container == nil then
                    break
                end
            end

            cookware = cookware or ControllerAutoCookingGetClosestValidCookware(inst, cookwares, true, opened_container)
            if cookware == nil then
                repeat
                    ControllerAutoCookingTryWalkTo(inst, ControllerAutoCookingGetHarvestTarget(inst))
                    ControllerAutoCookingSleep()
                    cookware = ControllerAutoCookingGetClosestValidCookware(inst, cookwares, true, opened_container)
                until cookware ~= nil or controller_auto_cooking_thread == nil
            end

            if cookware == nil then
                break
            elseif ControllerAutoCookingCanRummage(cookware) then
                if not ControllerAutoCookingHaveEnoughItems(inst, items) then
                    break
                end
                ControllerAutoCookingDoRummage(inst, cookware)
                if not ControllerAutoCookingHaveEnoughItems(inst, items) then
                    break
                end
                if not ControllerAutoCookingTakeOutItemsInCookware(inst, cookware) then
                    StopControllerAutoCooking(inst, "autocook_stop", false)
                    return
                end
                ControllerAutoCookingDoFillUpAndCook(inst, cookware, items, cookwares)
            elseif ControllerAutoCookingCanHarvest(cookware) then
                ControllerAutoCookingDoHarvest(inst, cookware)
            else
                ControllerAutoCookingSleep()
            end
        end

        ControllerAutoCookingHarvestOnly(inst, false)
    end

    if inst ~= nil and inst.StartThread ~= nil then
        controller_auto_cooking_thread = inst:StartThread(cooking_thread)
    elseif G.StartThread ~= nil then
        controller_auto_cooking_thread = G.StartThread(cooking_thread, CONTROLLER_AUTO_COOKING_THREAD_ID)
    end
end

local function ControllerAutoCookingCheckCookwareItems(inst)
    local item_list = {}
    for container in pairs(ControllerAutoCookingGetOpenContainers(inst)) do
        local container_replica = container.replica ~= nil and container.replica.container or nil
        local buttoninfo = container_replica ~= nil and container_replica.widget ~= nil and container_replica.widget.buttoninfo or nil
        local valid = buttoninfo ~= nil and buttoninfo.validfn ~= nil and buttoninfo.validfn(container)
        if container_replica ~= nil
            and controller_auto_cooking_supported_cookwares[container.prefab]
            and valid then

            for _, item in pairs(container_replica:GetItems()) do
                table.insert(item_list, item)
            end
            return item_list, ControllerAutoCookingIsCookwareMorph("portablespicer", container.prefab) and CONTROLLER_AUTO_COOKING_SEASONING or CONTROLLER_AUTO_COOKING_COOKING, container
        end
    end
    return nil
end

local function ControllerAutoCookingFindCookware(inst, prefab, canttags)
    if G.FindEntity == nil then
        return nil
    end

    return G.FindEntity(inst, CONTROLLER_AUTO_COOKING_RANGE, function(target)
        return ControllerAutoCookingIsCookwareMorph(prefab, target.prefab)
    end, CONTROLLER_AUTO_COOKING_MUST_TAGS, canttags)
end

local function ControllerAutoCookingGetStartCookware(inst, cookware_type)
    local canttags = controller_auto_cooking_ismasterchef and CONTROLLER_AUTO_COOKING_CANT_TAGS or CONTROLLER_AUTO_COOKING_NO_MASTERCHEF_CANT_TAGS
    if cookware_type == CONTROLLER_AUTO_COOKING_COOKING then
        return ControllerAutoCookingFindCookware(inst, "portablecookpot", canttags)
            or ControllerAutoCookingFindCookware(inst, "cookpot", canttags)
    elseif cookware_type == CONTROLLER_AUTO_COOKING_SEASONING then
        return ControllerAutoCookingFindCookware(inst, "portablespicer", canttags)
    end
    return nil
end

local function ControllerAutoCookingGetStartingCookwares(inst, first_cookware, items, cooking_type)
    local cookwares = {first_cookware}
    if first_cookware == nil or first_cookware.Transform == nil or G.TheSim == nil then
        return cookwares
    end

    local target_prefab = first_cookware.prefab
    local x, y, z = first_cookware.Transform:GetWorldPosition()
    local ents = G.TheSim:FindEntities(x, 0, z, CONTROLLER_AUTO_COOKING_RANGE, CONTROLLER_AUTO_COOKING_MUST_TAGS, controller_auto_cooking_ismasterchef and CONTROLLER_AUTO_COOKING_CANT_TAGS or CONTROLLER_AUTO_COOKING_NO_MASTERCHEF_CANT_TAGS)

    if not controller_auto_cooking_should_harvest or cooking_type ~= CONTROLLER_AUTO_COOKING_COOKING or controller_auto_cooking_cooking == nil then
        for _, ent in ipairs(ents) do
            if ent ~= first_cookware and ControllerAutoCookingIsCookwareMorph(target_prefab, ent.prefab) then
                table.insert(cookwares, ent)
            end
        end
        return cookwares
    end

    local item_prefabs = {}
    for i, item in ipairs(items) do
        item_prefabs[i] = item.prefab
    end

    local cooking_time = nil
    local ok, _, time = SafePCall(function()
        return controller_auto_cooking_cooking.CalculateRecipe(target_prefab, item_prefabs)
    end)
    if ok then
        cooking_time = time
    end

    cooking_time = (cooking_time or 10) * (G.TUNING ~= nil and G.TUNING.BASE_COOK_TIME or 1)
    if target_prefab == "portablecookpot" and G.TUNING ~= nil then
        cooking_time = cooking_time * (G.TUNING.PORTABLE_COOK_POT_TIME_MULTIPLIER or 1)
    elseif target_prefab == "medal_cookpot" and SafeRawGet(G, "TUNING_MEDAL") ~= nil and G.TUNING_MEDAL.PORTABLE_COOK_POT_TIME_MULTIPLIER ~= nil then
        cooking_time = cooking_time * G.TUNING_MEDAL.PORTABLE_COOK_POT_TIME_MULTIPLIER
    end

    local mathlib = SafeRawGet(G, "math") or math
    local needed_num = mathlib.ceil(cooking_time / CONTROLLER_AUTO_COOKING_COOKPOT_DIVISOR) + 1
    local current_num = 0
    for _, ent in ipairs(ents) do
        if ent ~= first_cookware and ControllerAutoCookingIsCookwareMorph(target_prefab, ent.prefab) then
            table.insert(cookwares, ent)
            current_num = current_num + 1
            if current_num >= needed_num then
                break
            end
        end
    end
    return cookwares
end

local function ControllerAutoCookingRememberRecipeFromCookware(cookware)
    local container = cookware ~= nil and cookware.replica ~= nil and cookware.replica.container or nil
    if container == nil or container.GetItems == nil then
        return
    end

    local items = {}
    for _, item in pairs(container:GetItems()) do
        if item ~= nil and item.prefab ~= nil then
            table.insert(items, {prefab = item.prefab})
        end
    end

    if #items > 0 then
        controller_auto_cooking_last_recipe = items
        controller_auto_cooking_last_recipe_type = ControllerAutoCookingIsCookwareMorph("portablespicer", cookware.prefab) and CONTROLLER_AUTO_COOKING_SEASONING or CONTROLLER_AUTO_COOKING_COOKING
    end
end

local function ControllerAutoCookingStart(pc, override_data)
    local inst = pc ~= nil and pc.inst or G.ThePlayer
    if inst == nil then
        return false
    end

    if controller_auto_cooking_thread ~= nil then
        StopControllerAutoCooking(inst, "autocook_stop", false)
        return true
    end

    local items, cooking_type, start_cookware
    if override_data ~= nil then
        items, cooking_type, start_cookware = override_data[1], override_data[2], override_data[3]
    else
        items, cooking_type, start_cookware = ControllerAutoCookingCheckCookwareItems(inst)
        if items == nil then
            items = controller_auto_cooking_last_recipe
            cooking_type = controller_auto_cooking_last_recipe_type
        end
    end

    if items == nil or cooking_type == nil then
        return false
    end

    controller_auto_cooking_ismasterchef = inst.HasTag ~= nil and inst:HasTag("masterchef")
    controller_auto_cooking_should_harvest = true

    if start_cookware == nil and not ControllerAutoCookingHaveEnoughItems(inst, items) then
        controller_auto_cooking_last_recipe = items
        controller_auto_cooking_last_recipe_type = cooking_type
        ControllerAutoCookingHarvestOnly(inst, true)
        return true
    end

    local first_cookware = start_cookware or ControllerAutoCookingGetStartCookware(inst, cooking_type)
    if first_cookware ~= nil then
        controller_auto_cooking_last_recipe = items
        controller_auto_cooking_last_recipe_type = cooking_type
        controller_auto_cooking_harvesting_list = {}
        SayControllerTip(inst, "autocook_start", Text("autocook_start"), 0.5)
        ControllerAutoCookingAutoCooking(inst, items, ControllerAutoCookingGetStartingCookwares(inst, first_cookware, items, cooking_type))
        return true
    elseif cooking_type == CONTROLLER_AUTO_COOKING_SEASONING then
        SayControllerTip(inst, controller_auto_cooking_ismasterchef and "autocook_no_spicer" or "autocook_no_masterchef", Text(controller_auto_cooking_ismasterchef and "autocook_no_spicer" or "autocook_no_masterchef"), 1.0)
        return true
    elseif cooking_type == CONTROLLER_AUTO_COOKING_COOKING then
        SayControllerTip(inst, "autocook_no_cookpot", Text("autocook_no_cookpot"), 1.0)
        return true
    end

    return false
end

local function TryControllerAutoCookingControl(pc, control, down)
    if not down or pc == nil or pc.inst == nil then
        return false
    end

    if not IsControllerBuildControl(control) or not IsActualRightShoulderPressed() then
        return false
    end

    if controller_auto_cooking_thread ~= nil then
        return ControllerAutoCookingStart(pc)
    end

    local items, cooking_type, cookware = ControllerAutoCookingCheckCookwareItems(pc.inst)
    if items ~= nil then
        return ControllerAutoCookingStart(pc, {items, cooking_type, cookware})
    end

    if controller_auto_cooking_last_recipe == nil then
        return false
    end

    controller_auto_cooking_ismasterchef = pc.inst.HasTag ~= nil and pc.inst:HasTag("masterchef")
    if ControllerAutoCookingGetStartCookware(pc.inst, controller_auto_cooking_last_recipe_type) == nil then
        return false
    end

    return ControllerAutoCookingStart(pc)
end

do
    local ok, containers = SafePCall(function()
        return require("containers")
    end)
    local params = ok and containers ~= nil and containers.params or nil
    if params ~= nil then
        for cookware in pairs(controller_auto_cooking_supported_cookwares) do
            local buttoninfo = params[cookware] ~= nil and params[cookware].widget ~= nil and params[cookware].widget.buttoninfo or nil
            local old_button_fn = buttoninfo ~= nil and buttoninfo.fn or nil
            if old_button_fn ~= nil and not buttoninfo._aq_controller_auto_cooking_wrapped then
                buttoninfo._aq_controller_auto_cooking_wrapped = true
                buttoninfo.fn = function(inst, ...)
                    if controller_auto_cooking_thread == nil then
                        ControllerAutoCookingRememberRecipeFromCookware(inst)
                    end
                    return old_button_fn(inst, ...)
                end
            end
        end
    end
end

return
{
    Stop = StopControllerAutoCooking,
    TryControl = TryControllerAutoCookingControl,
    IsRunning = function()
        return controller_auto_cooking_thread ~= nil
    end,
}
end

return MakeControllerAutoCooking
