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
local configured_range = deps.AUTO_COOKING_RANGE
local CONTROLLER_AUTO_COOKING_RANGE = (configured_range == 4 or configured_range == 6
    or configured_range == 8 or configured_range == 12) and configured_range or 6
local CONTROLLER_AUTO_COOKING_AUTO_CLOSE_RANGE = 4
local CONTROLLER_AUTO_COOKING_MAX_HARVEST_DIST = 15
local CONTROLLER_AUTO_COOKING_SLEEP = (G.FRAMES or 1 / 30) * 3
local CONTROLLER_AUTO_COOKING_COOKPOT_DIVISOR = 2
local CONTROLLER_AUTO_COOKING_ACTION_TIMEOUT = 6
local CONTROLLER_AUTO_COOKING_TRANSFER_TIMEOUT = 5
local CONTROLLER_AUTO_COOKING_MAX_ATTEMPTS = 3
local CONTROLLER_AUTO_COOKING_MAX_REOPENS = 2
local CONTROLLER_AUTO_COOKING_MUST_TAGS = {"stewer"}
local CONTROLLER_AUTO_COOKING_CANT_TAGS = {"INLIMBO", "burnt"}
local CONTROLLER_AUTO_COOKING_NO_MASTERCHEF_CANT_TAGS = {"INLIMBO", "burnt", "mastercookware"}
local CONTROLLER_AUTO_COOKING_COOKING = "cooking"
local CONTROLLER_AUTO_COOKING_SEASONING = "seasoning"

local controller_auto_cooking_thread = nil
local controller_auto_cooking_last_recipe = nil
local controller_auto_cooking_last_recipe_type = nil
local controller_auto_cooking_harvesting_list = {}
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
    local task = controller_auto_cooking_thread
    local function send()
        if task == nil or task ~= controller_auto_cooking_thread then
            return
        end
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
    local seen = {}
    local function add(container)
        if container ~= nil and not seen[container] then
            seen[container] = true
            containers[#containers + 1] = container
        end
    end
    add(inventory:GetActiveItem())
    add(inventory)
    add(inventory:GetOverflowContainer())
    if not inv_only then
        for container in pairs(ControllerAutoCookingGetOpenContainers(inst)) do
            if not controller_auto_cooking_supported_cookwares[container.prefab] then
                add(container.replica ~= nil and container.replica.container or nil)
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

local function ControllerAutoCookingCanContinue(inst, cookware)
    if controller_auto_cooking_thread == nil then
        return false, "autocook_cancel_by_b"
    end
    if not IsValidEntity(inst) or inst:HasTag("playerghost") or inst:HasTag("dead")
        or not IsValidEntity(cookware) or cookware:HasTag("burnt") then
        return false, "autocook_target_lost"
    end
    return true
end

local function ControllerAutoCookingWaitFor(inst, cookware, test, timeout, require_open)
    local task = controller_auto_cooking_thread
    local elapsed = 0
    local started = G.GetTime ~= nil and G.GetTime() or nil
    repeat
        local active, reason = ControllerAutoCookingCanContinue(inst, cookware)
        if not active or task ~= controller_auto_cooking_thread then
            return false, reason or "autocook_cancel_by_b"
        end
        local container = cookware.replica ~= nil and cookware.replica.container or nil
        if container == nil then
            return false, "autocook_target_lost"
        end
        if require_open and not container:IsOpenedBy(inst) then
            return false, "autocook_container_closed"
        end
        if test() then
            return true
        end
        if elapsed >= timeout then
            return false, "autocook_action_timeout"
        end
        ControllerAutoCookingSleep()
        elapsed = started ~= nil and G.GetTime() - started or elapsed + CONTROLLER_AUTO_COOKING_SLEEP
    until false
end

-- Slot previews can be updated before the server confirms an inventory RPC.
local function ControllerAutoCookingReplicaReady(replica)
    if replica.IsBusy ~= nil then
        return not replica:IsBusy()
    end
    local classified = replica.classified
    return classified == nil or classified.IsBusy == nil or not classified:IsBusy()
end

-- A recipe is a snapshot of slot contents, independent of moved/deleted entities.
local function ControllerAutoCookingSnapshotRecipe(container)
    local items = {}
    for slot = 1, container:GetNumSlots() do
        local item = container:GetItemInSlot(slot)
        if item ~= nil and item.prefab ~= nil then
            items[#items + 1] = {prefab = item.prefab}
        end
    end
    return items
end

local function ControllerAutoCookingRecipeState(container, items)
    local required = ControllerAutoCookingFormatItemsAmount(items)
    local actual = ControllerAutoCookingFormatItemsAmount(ControllerAutoCookingSnapshotRecipe(container))
    for prefab, count in pairs(actual) do
        if count > (required[prefab] or 0) then
            return nil, "autocook_recipe_changed"
        end
    end
    local missing = {}
    for _, item in ipairs(items) do
        local count = actual[item.prefab] or 0
        if count > 0 then
            actual[item.prefab] = count - 1
        else
            missing[#missing + 1] = item
        end
    end
    return missing
end

local function ControllerAutoCookingRecipeReady(cookware, items)
    local container = cookware.replica.container
    if #items ~= container:GetNumSlots() then
        return false
    end
    local missing = ControllerAutoCookingRecipeState(container, items)
    local buttoninfo = container.widget ~= nil and container.widget.buttoninfo or nil
    if missing == nil or #missing ~= 0 or not container:IsFull()
        or not ControllerAutoCookingReplicaReady(container)
        or buttoninfo == nil or type(buttoninfo.fn) ~= "function" then
        return false
    end
    if buttoninfo.validfn ~= nil then
        local ok, valid = SafePCall(function() return buttoninfo.validfn(cookware) end)
        return ok and valid
    end
    return true
end

local function ControllerAutoCookingTakeOutItemsInCookware(inst, cookware)
    local container = cookware.replica.container
    -- Drain one slot at a time and confirm it, preserving contents on failure.
    for slot = 1, container:GetNumSlots() do
        local ready, reason = ControllerAutoCookingWaitFor(inst, cookware, function()
            return ControllerAutoCookingReplicaReady(container)
        end, CONTROLLER_AUTO_COOKING_TRANSFER_TIMEOUT, true)
        if not ready then return false, reason end
        if container:GetItemInSlot(slot) ~= nil then
            if not container:IsOpenedBy(inst) then
                return false, "autocook_container_closed"
            end
            local inventory = inst.replica ~= nil and inst.replica.inventory or nil
            local backpack = inventory ~= nil and inventory:GetOverflowContainer() or nil
            local destination = nil
            if inventory == nil then
                return false, "autocook_target_lost"
            elseif inventory:IsFull() then
                if backpack == nil or backpack:IsFull() then
                    return false, "autocook_no_space"
                end
                destination = backpack.inst
            end
            if G.SendRPCToServer == nil or G.RPC == nil then
                return false, "autocook_action_timeout"
            end
            G.SendRPCToServer(G.RPC.MoveItemFromAllOfSlot, slot, cookware, destination)
            local ok, reason = ControllerAutoCookingWaitFor(inst, cookware, function()
                return ControllerAutoCookingReplicaReady(container) and container:GetItemInSlot(slot) == nil
            end, CONTROLLER_AUTO_COOKING_TRANSFER_TIMEOUT, true)
            if not ok then
                return false, reason
            end
        end
    end
    return true
end

local function StopControllerAutoCooking(pc_or_inst, reason, silent)
    if controller_auto_cooking_thread == nil then
        return false
    end

    local task = controller_auto_cooking_thread
    controller_auto_cooking_thread = nil
    if task.co ~= nil and task.co ~= coroutine.running() and G.KillThread ~= nil then
        G.KillThread(task)
    elseif task.SetList ~= nil then
        task:SetList(nil)
    end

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

local function ControllerAutoCookingDoHarvest(inst, target)
    if target == nil or G.BufferedAction == nil or G.ACTIONS == nil then
        return false, "autocook_target_lost"
    end
    for attempt = 1, CONTROLLER_AUTO_COOKING_MAX_ATTEMPTS do
        local active, reason = ControllerAutoCookingCanContinue(inst, target)
        if not active then return false, reason end
        if not ControllerAutoCookingCanHarvest(target) then
            ControllerAutoCookingRemoveArrayValue(controller_auto_cooking_harvesting_list, target)
            return true
        end
        local act = G.BufferedAction(inst, target, G.ACTIONS.HARVEST)
        ControllerAutoCookingSendLeftClickAction(inst, act, target)
        local ok
        ok, reason = ControllerAutoCookingWaitFor(inst, target, function()
            return not ControllerAutoCookingCanHarvest(target)
        end, CONTROLLER_AUTO_COOKING_ACTION_TIMEOUT)
        if ok then
            ControllerAutoCookingRemoveArrayValue(controller_auto_cooking_harvesting_list, target)
            return true
        elseif reason ~= "autocook_action_timeout" then
            return false, reason
        end
    end
    return false, "autocook_action_timeout"
end

local function ControllerAutoCookingDoRummage(inst, target)
    if target == nil or G.BufferedAction == nil or G.ACTIONS == nil then
        return false, "autocook_target_lost"
    end
    for attempt = 1, CONTROLLER_AUTO_COOKING_MAX_ATTEMPTS do
        local active, reason = ControllerAutoCookingCanContinue(inst, target)
        if not active then return false, reason end
        local container = target.replica ~= nil and target.replica.container or nil
        if container == nil then return false, "autocook_target_lost" end
        if container:IsOpenedBy(inst) then return true end
        if not container:CanBeOpened() then return false, "autocook_container_closed" end
        ControllerAutoCookingSendLeftClickAction(inst, G.BufferedAction(inst, target, G.ACTIONS.RUMMAGE), target)
        local ok
        ok, reason = ControllerAutoCookingWaitFor(inst, target, function()
            return container:IsOpenedBy(inst)
        end, CONTROLLER_AUTO_COOKING_ACTION_TIMEOUT)
        if ok then
            ControllerAutoCookingRemoveArrayValue(controller_auto_cooking_harvesting_list, target)
            return true
        elseif reason ~= "autocook_action_timeout" then
            return false, reason
        end
    end
    return false, "autocook_action_timeout"
end

local function ControllerAutoCookingTryWalkTo(inst, target)
    if target ~= nil and inst ~= nil and target.IsNear ~= nil and not target:IsNear(inst, 2) and G.BufferedAction ~= nil and G.ACTIONS ~= nil then
        local pos = target:GetPosition()
        local act = G.BufferedAction(inst, target, G.ACTIONS.WALKTO, nil, pos)
        if not inst:HasTag("moving") and inst:HasTag("idle") then
            ControllerAutoCookingSendLeftClickAction(inst, act)
        end
    end
end

local function ControllerAutoCookingFindEndlessTarget(inst)
    return controller_auto_cooking_supported_cookwares[inst.prefab] and ControllerAutoCookingCanHarvest(inst)
end

local function ControllerAutoCookingHarvestOnly(inst, endless)
    local function harvest_thread()
        while controller_auto_cooking_thread ~= nil and IsValidEntity(inst) do
            if endless then
                local target = G.TheSim ~= nil and G.TheSim:FindEntities(inst:GetPosition().x, 0, inst:GetPosition().z, CONTROLLER_AUTO_COOKING_RANGE, CONTROLLER_AUTO_COOKING_MUST_TAGS, CONTROLLER_AUTO_COOKING_CANT_TAGS) or nil
                target = target ~= nil and ControllerAutoCookingGetClosestTarget(inst, target, ControllerAutoCookingFindEndlessTarget) or nil
                if target ~= nil then
                    local ok, reason = ControllerAutoCookingDoHarvest(inst, target)
                    if not ok then
                        StopControllerAutoCooking(inst, reason, false)
                        return
                    end
                else
                    ControllerAutoCookingSleep()
                end
            else
                local target, can_harvest = ControllerAutoCookingGetHarvestTarget(inst)
                if target == nil then
                    break
                end
                if can_harvest then
                    local ok, reason = ControllerAutoCookingDoHarvest(inst, target)
                    if not ok then
                        StopControllerAutoCooking(inst, reason, false)
                        return
                    end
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

local function ControllerAutoCookingHasStarted(inst, cookware)
    local container = cookware.replica.container
    local stewer = cookware.components ~= nil and cookware.components.stewer or nil
    if stewer ~= nil and stewer.IsCooking ~= nil then
        return stewer:IsCooking() or cookware:HasTag("donecooking")
    end
    return cookware:HasTag("donecooking")
        or cookware:HasTag("cooking")
        or (not container:IsOpenedBy(inst) and not container:CanBeOpened())
end

local function ControllerAutoCookingDoButtonFn(inst, cookware, items)
    local container = cookware.replica.container
    for attempt = 1, CONTROLLER_AUTO_COOKING_MAX_ATTEMPTS do
        local active, reason = ControllerAutoCookingCanContinue(inst, cookware)
        if not active then return false, reason end
        -- A previous request can finish while its acknowledgement is delayed.
        if attempt > 1 and ControllerAutoCookingHasStarted(inst, cookware) then
            break
        end
        if not container:IsOpenedBy(inst) then
            local opened
            opened, reason = ControllerAutoCookingDoRummage(inst, cookware)
            if not opened then return false, reason end
        end
        if not ControllerAutoCookingRecipeReady(cookware, items) then
            return false, "autocook_recipe_changed"
        end
        container.widget.buttoninfo.fn(cookware, inst)
        local ok
        ok, reason = ControllerAutoCookingWaitFor(inst, cookware, function()
            return ControllerAutoCookingHasStarted(inst, cookware)
        end, CONTROLLER_AUTO_COOKING_ACTION_TIMEOUT)
        if ok then break end
        if reason ~= "autocook_action_timeout" then return false, reason end
        if attempt == CONTROLLER_AUTO_COOKING_MAX_ATTEMPTS then
            return false, "autocook_cook_timeout"
        end
    end
    if not ControllerAutoCookingTableContains(controller_auto_cooking_harvesting_list, cookware) then
        table.insert(controller_auto_cooking_harvesting_list, cookware)
    end
    return true
end

local function ControllerAutoCookingDoFillUpAndCook(inst, cookware, items)
    local container = cookware ~= nil and cookware.replica ~= nil and cookware.replica.container or nil
    if container == nil then return false, "autocook_target_lost" end
    if #items ~= container:GetNumSlots() then return false, "autocook_recipe_changed" end
    local reopens = 0
    local transfers = 0
    local function ensure_open()
        if container:IsOpenedBy(inst) then return true end
        if reopens >= CONTROLLER_AUTO_COOKING_MAX_REOPENS then
            return false, "autocook_container_closed"
        end
        reopens = reopens + 1
        return ControllerAutoCookingDoRummage(inst, cookware)
    end
    local function wait_open(test)
        local ok, reason = ControllerAutoCookingWaitFor(inst, cookware, test,
            CONTROLLER_AUTO_COOKING_TRANSFER_TIMEOUT, true)
        if not ok and reason == "autocook_container_closed" then
            local opened
            opened, reason = ensure_open()
            if not opened then return false, reason end
            ok, reason = ControllerAutoCookingWaitFor(inst, cookware, test,
                CONTROLLER_AUTO_COOKING_TRANSFER_TIMEOUT, true)
        end
        return ok, reason == "autocook_action_timeout" and "autocook_fill_timeout" or reason
    end
    while true do
        local active, reason = ControllerAutoCookingCanContinue(inst, cookware)
        if not active then return false, reason end
        local opened
        opened, reason = ensure_open()
        if not opened then return false, reason end
        local ready
        ready, reason = wait_open(function() return ControllerAutoCookingReplicaReady(container) end)
        if not ready then return false, reason end
        local missing
        missing, reason = ControllerAutoCookingRecipeState(container, items)
        if missing == nil then return false, reason end
        if #missing == 0 then
            return ControllerAutoCookingDoButtonFn(inst, cookware, items)
        end
        local item = missing[1]
        local source, slot
        ready, reason = wait_open(function()
            -- The previous stack/slot may have changed while waiting for sync.
            source, slot = ControllerAutoCookingGetItemSlot(inst, item)
            return source == nil or (ControllerAutoCookingReplicaReady(source)
                and ControllerAutoCookingReplicaReady(container))
        end)
        if not ready then return false, reason end
        if source == nil or slot == nil then return false, "autocook_missing_items" end
        local before = #missing
        local current = ControllerAutoCookingRecipeState(container, items)
        if current == nil or #current ~= before or current[1].prefab ~= item.prefab then
            return false, "autocook_recipe_changed"
        end
        transfers = transfers + 1
        if transfers > #items then return false, "autocook_recipe_changed" end
        if source.MoveItemFromCountOfSlot ~= nil then
            source:MoveItemFromCountOfSlot(slot, cookware, 1)
        elseif source.MoveItemFromAllOfSlot ~= nil then
            source:MoveItemFromAllOfSlot(slot, cookware)
        else
            return false, "autocook_missing_items"
        end
        local function arrived()
            if not ControllerAutoCookingReplicaReady(container)
                or not ControllerAutoCookingReplicaReady(source) then
                return false
            end
            local remaining = ControllerAutoCookingRecipeState(container, items)
            -- A mismatch is handled before another transfer can be sent.
            return remaining == nil or #remaining < before
        end
        -- Preserve an in-flight transfer while recovering an accidental close.
        local ok
        ok, reason = wait_open(arrived)
        if not ok then
            -- Do not resend an unacknowledged item transfer: it may still arrive.
            return false, reason == "autocook_action_timeout" and "autocook_fill_timeout" or reason
        end
    end
end

local function ControllerAutoCookingGetClosestValidCookware(inst, cookwares, actioncheck, container, cant_cookwares)
    return ControllerAutoCookingGetClosestTarget(inst, cookwares, function(target)
        return not (container ~= nil and not container:IsNear(target, CONTROLLER_AUTO_COOKING_AUTO_CLOSE_RANGE)
            or actioncheck and not (ControllerAutoCookingCanHarvest(target) or ControllerAutoCookingCanRummage(target))
            or cant_cookwares ~= nil and ControllerAutoCookingTableContains(cant_cookwares, target))
    end)
end

local function ControllerAutoCookingAutoCooking(inst, items, cookwares)
    local function pause(cookware, reason)
        print("[AQ AutoCooking] stopped reason=" .. tostring(reason) .. " cookware=" .. tostring(cookware ~= nil and cookware.prefab or nil))
        StopControllerAutoCooking(inst, reason or "autocook_stop", false)
    end
    local function with_pot(containers, cookware)
        local replica = cookware ~= nil and cookware.replica ~= nil and cookware.replica.container or nil
        if replica ~= nil and replica:IsOpenedBy(inst) then
            containers[#containers + 1] = replica
        end
        return containers
    end
    local function cooking_thread()
        while controller_auto_cooking_thread ~= nil and IsValidEntity(inst) do
            local cookware = nil
            for candidate in pairs(ControllerAutoCookingGetOpenContainers(inst)) do
                local container = candidate.replica ~= nil and candidate.replica.container or nil
                if container ~= nil and container.type == "cooker"
                    and ControllerAutoCookingTableContains(cookwares, candidate) then
                    cookware = candidate
                    break
                end
            end

            local opened_container = nil
            local checking = with_pot(ControllerAutoCookingGetDefaultCheckingContainers(inst, true), cookware)
            if not ControllerAutoCookingHaveEnoughItems(inst, items, checking) then
                for candidate in pairs(ControllerAutoCookingGetOpenContainers(inst)) do
                    local container = candidate.replica ~= nil and candidate.replica.container or nil
                    if container ~= nil and container.type == "chest" then
                        local available = with_pot(ControllerAutoCookingGetDefaultCheckingContainers(inst, true), cookware)
                        available[#available + 1] = container
                        if ControllerAutoCookingHaveEnoughItems(inst, items, available) then
                            opened_container = candidate
                            break
                        end
                    end
                end
                if opened_container == nil then
                    if cookware ~= nil and not cookware.replica.container:IsEmpty() then
                        pause(cookware, "autocook_missing_items")
                        return
                    end
                    break
                end
            end

            cookware = cookware or ControllerAutoCookingGetClosestValidCookware(inst, cookwares, true, opened_container)
            if cookware == nil then
                repeat
                    ControllerAutoCookingTryWalkTo(inst, ControllerAutoCookingGetHarvestTarget(inst))
                    ControllerAutoCookingSleep()
                    cookware = ControllerAutoCookingGetClosestValidCookware(inst, cookwares, true, opened_container)
                until cookware ~= nil or controller_auto_cooking_thread == nil or not IsValidEntity(inst)
            end
            if controller_auto_cooking_thread == nil then return end
            if cookware == nil then
                break
            elseif ControllerAutoCookingCanHarvest(cookware) then
                local ok, reason = ControllerAutoCookingDoHarvest(inst, cookware)
                if not ok then pause(cookware, reason) return end
            elseif ControllerAutoCookingCanRummage(cookware) then
                local ok, reason = ControllerAutoCookingDoRummage(inst, cookware)
                if not ok then pause(cookware, reason) return end
                local container = cookware.replica.container
                if ControllerAutoCookingRecipeState(container, items) == nil then
                    ok, reason = ControllerAutoCookingTakeOutItemsInCookware(inst, cookware)
                    if not ok then pause(cookware, reason) return end
                end
                -- Existing matching ingredients count toward this batch.
                local available = with_pot(ControllerAutoCookingGetDefaultCheckingContainers(inst), cookware)
                if not ControllerAutoCookingHaveEnoughItems(inst, items, available) then
                    pause(cookware, "autocook_missing_items")
                    return
                end
                ok, reason = ControllerAutoCookingDoFillUpAndCook(inst, cookware, items)
                if not ok then pause(cookware, reason) return end
            else
                ControllerAutoCookingSleep()
            end
        end

        if controller_auto_cooking_thread ~= nil then
            ControllerAutoCookingHarvestOnly(inst, false)
        end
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

            item_list = ControllerAutoCookingSnapshotRecipe(container_replica)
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

    local items = ControllerAutoCookingSnapshotRecipe(container)

    if #items > 0 and ControllerAutoCookingRecipeReady(cookware, items) then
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
