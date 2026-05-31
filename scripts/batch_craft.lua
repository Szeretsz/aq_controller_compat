local function MakeControllerBatchCraft(deps)
local G = deps.G
local ENABLE_BATCH_CRAFT = deps.ENABLE_BATCH_CRAFT
local SafeRawGet = deps.SafeRawGet
local SafePCall = deps.SafePCall
local IsValidEntity = deps.IsValidEntity
local UNSELECTABLE_TAGS = deps.UNSELECTABLE_TAGS
local Text = deps.Text
local SayByPlayer = deps.SayByPlayer
local SayControllerTip = deps.SayControllerTip
local IsControllerCraftingMenuOpen = deps.IsControllerCraftingMenuOpen
local IsControllerBuildControl = deps.IsControllerBuildControl
local IsActualRightShoulderPressed = deps.IsActualRightShoulderPressed

local CONTROLLER_CRAFT_THREAD_ID = "aq_controller_compat_craft_thread"
local CONTROLLER_CRAFT_COOLDOWN = 0.25
local controller_craft_last_time = 0
local controller_craft_last_recipe = nil
local controller_craft_last_skin = nil
local controller_craft_last_skin_by_recipe = {}

local function RecipeFromName(name)
    if name == nil then
        return nil
    end

    local all_recipes = SafeRawGet(G, "AllRecipes")
    if all_recipes ~= nil then
        return all_recipes[name]
    end

    return nil
end


local function NormalizeCraftSkinName(value)
    if value == nil then
        return nil
    end

    if type(value) == "string" and value ~= "" then
        return value
    end

    if type(value) ~= "table" then
        return nil
    end

    -- 常见皮肤字段。只从皮肤语义字段中取，避免把 recipe.name/product 误当成皮肤。
    local skin_fields = {
        "selected_skin", "current_skin", "active_skin", "hovered_skin", "highlighted_skin",
        "selectedskin", "currentskin", "activeskin", "hoverskin",
        "selected_skin_name", "current_skin_name", "active_skin_name", "hovered_skin_name",
        "selectedskinname", "currentskinname", "skin_name", "skinname",
        "recipe_skin", "recipe_skin_name", "product_skin", "product_skin_name",
        "skin", "skin_id", "skinid", "skin_prefab", "skinprefab",
        "build", "build_name", "atlas_skin", "image_skin",
    }

    for _, field in ipairs(skin_fields) do
        local skin = NormalizeCraftSkinName(value[field])
        if skin ~= nil then
            return skin
        end
    end

    -- 部分 spinner/dropdown 会把当前选项存在 selected/selectedItem/selectedOption 中，data/value 才是皮肤名。
    local selected_fields = {
        "selected", "selected_item", "selectedItem", "selected_option", "selectedOption",
        "current", "current_item", "currentItem", "current_option", "currentOption",
        "option", "choice", "data", "value",
    }

    for _, field in ipairs(selected_fields) do
        local child = value[field]
        if child ~= nil and child ~= value then
            if type(child) == "string" and child ~= "" then
                return child
            elseif type(child) == "table" then
                local skin = NormalizeCraftSkinName(child)
                if skin ~= nil then
                    return skin
                end
            end
        end
    end

    return nil
end

local function TryGetSkinByWidgetMethods(widget)
    if widget == nil or type(widget) ~= "table" then
        return nil
    end

    local method_names = {
        "GetSelectedSkin", "GetCurrentSkin", "GetActiveSkin", "GetSkin",
        "GetSelectedSkinName", "GetCurrentSkinName", "GetActiveSkinName", "GetSkinName",
        "GetRecipeSkin", "GetRecipeSkinName", "GetProductSkin", "GetProductSkinName",
        "GetSelectedSkinData", "GetCurrentSkinData",
    }

    for _, method_name in ipairs(method_names) do
        local fn = widget[method_name]
        if type(fn) == "function" then
            local ok, a, b = SafePCall(function()
                return fn(widget)
            end)
            if ok then
                local skin = NormalizeCraftSkinName(a) or NormalizeCraftSkinName(b)
                if skin ~= nil then
                    return skin
                end
            end
        end
    end

    return nil
end

local function FindSkinInWidget(widget, maxdepth, visited)
    if widget == nil or maxdepth == nil or maxdepth < 0 or type(widget) ~= "table" then
        return nil
    end

    visited = visited or {}
    if visited[widget] then
        return nil
    end
    visited[widget] = true

    local skin = TryGetSkinByWidgetMethods(widget) or NormalizeCraftSkinName(widget)
    if skin ~= nil then
        return skin
    end

    -- 优先深入常见皮肤控件，避免遍历大型 recipe_grid 时误读其它字符串。
    local priority_fields = {
        "skin_options", "skin_options_spinner", "skin_optionsspinner", "skin_spinner", "skinspinner",
        "skin_selector", "skinselector", "skin_panel", "skinpanel", "skins_panel", "skin_list",
        "skinslist", "skin_button", "skinbutton", "skin_buttons", "skins", "skin_data",
        "selected", "selected_item", "selectedItem", "selected_option", "selectedOption",
        "current", "current_item", "currentItem", "current_option", "currentOption",
        "recipe_popup", "recipepopup", "details", "detail_panel", "recipe_details",
    }

    for _, field in ipairs(priority_fields) do
        local child = widget[field]
        if child ~= nil and child ~= widget and type(child) == "table" then
            skin = FindSkinInWidget(child, maxdepth - 1, visited)
            if skin ~= nil then
                return skin
            end
        end
    end

    return nil
end

local function CleanRecipeSkin(recipe, skin)
    skin = NormalizeCraftSkinName(skin)
    if skin == nil then
        return nil
    end

    -- 防止把配方名/产物名误当成皮肤名。
    if recipe ~= nil then
        if skin == recipe.name or skin == recipe.product then
            return nil
        end
    end

    -- 如果这个字符串本身就是一个 recipe 名，也大概率不是皮肤。
    if RecipeFromName(skin) ~= nil then
        return nil
    end

    return skin
end

local function RecipeFromValue(value)
    if value == nil then
        return nil, nil
    end

    local valuetype = type(value)

    if valuetype == "string" then
        return RecipeFromName(value), nil
    end

    if valuetype ~= "table" then
        return nil, nil
    end

    -- 已经是 Recipe 表。
    if value.name ~= nil and (value.ingredients ~= nil or value.product ~= nil or value.builder_tag ~= nil or value.placer ~= nil) then
        return value, NormalizeCraftSkinName(value)
    end

    local direct_name_fields = {
        "recipe_name", "recipename", "recipeid", "recipe_id",
        "selected_recipe_name", "current_recipe_name", "opened_recipe_name",
        "highlighted_recipe_name", "hovered_recipe_name", "last_recipe_name",
        "recipe_str", "recipe_key", "recipeprefab", "recipe_prefab", "recname", "rec_name", "name",
    }

    for _, field in ipairs(direct_name_fields) do
        local recipe = RecipeFromName(value[field])
        if recipe ~= nil then
            return recipe, NormalizeCraftSkinName(value)
        end
    end

    local nested_fields = {
        "recipe", "selected_recipe", "current_recipe", "opened_recipe",
        "highlighted_recipe", "hovered_recipe", "last_recipe", "data", "item", "button",
        "recipe_button", "recipe_item", "recipe_popup", "recipepopup",
        "profile", "recipeprofile", "recipe_profile", "root", "parent_button", "controller_button",
    }

    for _, field in ipairs(nested_fields) do
        if value[field] ~= nil and value[field] ~= value then
            local recipe, skin = RecipeFromValue(value[field])
            if recipe ~= nil then
                return recipe, skin or NormalizeCraftSkinName(value)
            end
        end
    end

    return nil, nil
end

local function RememberControllerCraftRecipe(pc, builder, recipe, skin)
    local normalized_recipe, normalized_skin = RecipeFromValue(recipe)
    recipe = normalized_recipe or recipe
    skin = NormalizeCraftSkinName(skin) or normalized_skin

    if recipe == nil or type(recipe) ~= "table" or recipe.name == nil then
        return
    end

    skin = CleanRecipeSkin(recipe, skin)

    -- 如果这次从焦点控件只读到了 recipe，没有读到 skin，则沿用该 recipe 最近一次记录的皮肤.
    -- 如果读到了非空 skin，则更新该 recipe 的皮肤缓存。
    if skin == nil and controller_craft_last_skin_by_recipe ~= nil then
        skin = controller_craft_last_skin_by_recipe[recipe.name]
    elseif skin ~= nil and controller_craft_last_skin_by_recipe ~= nil then
        controller_craft_last_skin_by_recipe[recipe.name] = skin
    end

    controller_craft_last_recipe = recipe
    controller_craft_last_skin = skin

    if pc ~= nil then
        pc._aq_controller_last_recipe = recipe
        pc._aq_controller_last_skin = skin
    end

    if builder ~= nil then
        builder._aq_controller_last_recipe = recipe
        builder._aq_controller_last_skin = skin
    end
end

local function PatchBuilderForCraftRecord(inst)
    local builder = inst ~= nil and inst.replica ~= nil and inst.replica.builder or nil
    if builder == nil then
        return nil
    end

    if builder._aq_controller_craft_record_patched then
        return builder
    end

    builder._aq_controller_craft_record_patched = true

    if builder.MakeRecipeFromMenu ~= nil then
        local old_MakeRecipeFromMenu = builder.MakeRecipeFromMenu
        builder.MakeRecipeFromMenu = function(builder_self, recipe, skin, ...)
            RememberControllerCraftRecipe(nil, builder_self, recipe, skin)
            return old_MakeRecipeFromMenu(builder_self, recipe, skin, ...)
        end
    end

    if builder.MakeRecipeAtPoint ~= nil then
        local old_MakeRecipeAtPoint = builder.MakeRecipeAtPoint
        builder.MakeRecipeAtPoint = function(builder_self, recipe, pt, rot, skin, ...)
            RememberControllerCraftRecipe(nil, builder_self, recipe, skin)
            return old_MakeRecipeAtPoint(builder_self, recipe, pt, rot, skin, ...)
        end
    end

    -- 兼容部分版本/手柄 mod 直接调用 MakeRecipe 的情况。
    if builder.MakeRecipe ~= nil then
        local old_MakeRecipe = builder.MakeRecipe
        builder.MakeRecipe = function(builder_self, recipe, skin, ...)
            RememberControllerCraftRecipe(nil, builder_self, recipe, skin)
            return old_MakeRecipe(builder_self, recipe, skin, ...)
        end
    end

    if builder.BufferBuild ~= nil then
        local old_BufferBuild = builder.BufferBuild
        builder.BufferBuild = function(builder_self, recipe_name, ...)
            RememberControllerCraftRecipe(nil, builder_self, recipe_name, nil)
            return old_BufferBuild(builder_self, recipe_name, ...)
        end
    end

    return builder
end

local function IsWidgetDescendantOf(widget, root)
    if widget == nil or root == nil then
        return false
    end

    local cur = widget
    local depth = 0
    while cur ~= nil and depth < 32 do
        if cur == root then
            return true
        end
        cur = cur.parent
        depth = depth + 1
    end

    return false
end

local function GetFocusedWidget()
    if G.TheFrontEnd ~= nil and G.TheFrontEnd.GetFocusWidget ~= nil then
        local ok, widget = SafePCall(function()
            return G.TheFrontEnd:GetFocusWidget()
        end)
        if ok then
            return widget
        end
    end

    return nil
end

local function TryGetRecipeByWidgetMethods(widget)
    if widget == nil or type(widget) ~= "table" then
        return nil, nil
    end

    local method_names = {
        "GetCurrentRecipe", "GetSelectedRecipe", "GetFocusedRecipe", "GetFocusRecipe",
        "GetRecipe", "GetRecipeName", "GetSelectedRecipeName", "GetCurrentRecipeName",
        "GetRecipeForController", "GetRecipeButton",
    }

    for _, method_name in ipairs(method_names) do
        local fn = widget[method_name]
        if type(fn) == "function" then
            local ok, a, b = SafePCall(function()
                return fn(widget)
            end)
            if ok then
                local recipe, skin = RecipeFromValue(a)
                if recipe ~= nil then
                    return recipe, skin or (type(b) == "string" and b or nil)
                end
                recipe, skin = RecipeFromValue(b)
                if recipe ~= nil then
                    return recipe, skin
                end
            end
        end
    end

    return nil, nil
end

local function FindRecipeInWidget(widget, maxdepth, visited)
    if widget == nil or maxdepth == nil or maxdepth < 0 then
        return nil, nil
    end

    visited = visited or {}
    if visited[widget] then
        return nil, nil
    end
    visited[widget] = true

    local recipe, skin = TryGetRecipeByWidgetMethods(widget)
    if recipe ~= nil then
        return recipe, skin
    end

    recipe, skin = RecipeFromValue(widget)
    if recipe ~= nil then
        return recipe, skin
    end

    -- 优先检查“当前/选中/悬停/焦点”这类字段，避免递归到配方网格里随便拿到第一个配方。
    local priority_fields = {
        "focus", "focused", "focused_widget", "focused_item", "focus_item",
        "focus", "focused", "focused_widget", "focused_item", "focus_item",
        "selected", "selected_item", "selected_button", "selected_recipe_button",
        "hover", "hovered", "hovered_item", "hovered_button", "mouseover", "mouseover_item",
        "current", "current_item", "current_button", "opened", "opened_item",
        "last_selected", "last_selected_item", "last_recipe",
        "details", "detail_panel", "details_panel", "recipe_details", "recipe_popup", "recipepopup",
    }

    for _, field in ipairs(priority_fields) do
        local value = widget[field]
        if value ~= nil and value ~= widget and type(value) == "table" then
            recipe, skin = FindRecipeInWidget(value, maxdepth - 1, visited)
            if recipe ~= nil then
                return recipe, skin
            end
        else
            recipe, skin = RecipeFromValue(value)
            if recipe ~= nil then
                return recipe, skin
            end
        end
    end

    return nil, nil
end

local function GetRecipeFromCraftingMenu(inst)
    local hud = inst ~= nil and inst.HUD or nil
    local controls = hud ~= nil and hud.controls or nil
    if controls == nil then
        return nil, nil
    end

    local craftingmenu = controls.craftingmenu
    local focus_widget = GetFocusedWidget()

    -- 手柄制作栏中，当前焦点有时不是配方按钮本身，而是配方详情弹窗里的“制作/建造”按钮。
    -- 这时 recipe 通常挂在父级 recipepopup / details 控件上，所以必须沿 parent 链向上查找。
    if focus_widget ~= nil then
        local cur = focus_widget
        local depth = 0
        while cur ~= nil and depth < 12 do
            local recipe, skin = FindRecipeInWidget(cur, 3)
            if recipe ~= nil then
                return recipe, skin or FindSkinInWidget(cur, 3)
            end

            -- 额外检查常见父级字段，避免有些控件不是标准 parent 链。
            local parent_candidates = {cur.parent, cur.owner, cur.root, cur.recipe_popup, cur.recipepopup, cur.details, cur.detail_panel}
            for _, parent in ipairs(parent_candidates) do
                if parent ~= nil and parent ~= cur then
                    recipe, skin = FindRecipeInWidget(parent, 2)
                    if recipe ~= nil then
                        return recipe, skin or FindSkinInWidget(parent, 2)
                    end
                end
            end

            cur = cur.parent
            depth = depth + 1
        end
    end

    local candidates = {
        controls.recipepopup,
        craftingmenu ~= nil and craftingmenu.recipepopup or nil,
        craftingmenu ~= nil and craftingmenu.recipe_popup or nil,
        craftingmenu ~= nil and craftingmenu.details or nil,
        craftingmenu ~= nil and craftingmenu.details_panel or nil,
        craftingmenu ~= nil and craftingmenu.recipe_details or nil,
        craftingmenu ~= nil and craftingmenu.selected_recipe_button or nil,
        craftingmenu ~= nil and craftingmenu.focused_recipe_button or nil,
        craftingmenu ~= nil and craftingmenu.current_recipe_button or nil,
        craftingmenu ~= nil and craftingmenu.recipe_grid and craftingmenu.recipe_grid.focused_item or nil,
        craftingmenu ~= nil and craftingmenu.recipe_grid and craftingmenu.recipe_grid.selected_item or nil,
        craftingmenu ~= nil and craftingmenu.recipe_grid and craftingmenu.recipe_grid.focus or nil,
        craftingmenu,
        controls.crafttabs,
    }

    for _, widget in ipairs(candidates) do
        if widget ~= nil then
            local recipe, skin = FindRecipeInWidget(widget, 3)
            if recipe ~= nil then
                return recipe, skin or FindSkinInWidget(widget, 3)
            end
        end
    end

    return nil, nil
end

local function RecordCurrentCraftingMenuRecipe(pc)
    if pc == nil or pc.inst == nil then
        return nil, nil
    end

    -- 不再要求制作栏处于打开状态。
    -- 手柄 mod 可能在制作栏界面中先拦截 RT，导致这里读不到 IsCraftingOpen；
    -- 因此只要能从当前焦点/弹窗/制作控件中读到配方，就立即刷新“上一次批量制作配方”。
    local builder = PatchBuilderForCraftRecord(pc.inst)
    local recipe, skin = GetRecipeFromCraftingMenu(pc.inst)
    if recipe ~= nil then
        RememberControllerCraftRecipe(pc, builder, recipe, skin)
    end

    return recipe, skin
end

local function GetControllerBatchCraftRecipe(pc, builder)
    -- 优先使用当前制作栏/焦点控件中的配方；读不到时，再使用最近一次普通制作记录的配方。
    -- 这样可以解决：打开制作栏时 RT 被手柄 mod 先处理，当前控件读不到；
    -- 但玩家正常制作过其他物品后，builder hook 会刷新 last_recipe，右肩键+RT 就能跟随更新。
    local recipe, skin = GetRecipeFromCraftingMenu(pc ~= nil and pc.inst or nil)
    if recipe ~= nil then
        skin = CleanRecipeSkin(recipe, skin) or (controller_craft_last_skin_by_recipe ~= nil and controller_craft_last_skin_by_recipe[recipe.name] or nil)
        RememberControllerCraftRecipe(pc, builder, recipe, skin)
        return recipe, skin
    end

    if pc ~= nil and pc._aq_controller_last_recipe ~= nil then
        return pc._aq_controller_last_recipe, pc._aq_controller_last_skin
    end

    if builder ~= nil and builder._aq_controller_last_recipe ~= nil then
        return builder._aq_controller_last_recipe, builder._aq_controller_last_skin
    end

    return controller_craft_last_recipe, controller_craft_last_skin
end

local function CanBuilderMakeRecipe(builder, recipe)
    if builder == nil or recipe == nil or recipe.name == nil or builder.CanBuild == nil then
        return false
    end

    local ok, result = SafePCall(function()
        return builder:CanBuild(recipe.name)
    end)

    return ok and result == true
end

local function StringStartsWith(value, prefix)
    if value == nil or prefix == nil or type(value) ~= "string" or type(prefix) ~= "string" then
        return false
    end

    local stringlib = SafeRawGet(G, "string")
    if stringlib ~= nil and stringlib.sub ~= nil then
        return stringlib.sub(value, 1, #prefix) == prefix
    end

    return false
end

local function RecipeHasFilter(recipe, filter_name)
    if recipe == nil or filter_name == nil then
        return false
    end

    local filters = recipe.filters
    if filters ~= nil then
        for _, filter in pairs(filters) do
            if filter == filter_name then
                return true
            end
            if type(filter) == "table" and (filter.name == filter_name or filter.key == filter_name) then
                return true
            end
        end
    end

    return false
end

local function IsSculptureRecipe(recipe)
    if recipe == nil then
        return false
    end

    if RecipeHasFilter(recipe, "SCULPTING") or RecipeHasFilter(recipe, "SCULPTURES") then
        return true
    end

    local tab = recipe.tab
    local rec_tabs = SafeRawGet(G, "RECIPETABS")
    if rec_tabs ~= nil and rec_tabs.SCULPTING ~= nil and tab == rec_tabs.SCULPTING then
        return true
    end

    local builder_tag = recipe.builder_tag or recipe.buildertag
    if builder_tag == "sculpting" or builder_tag == "sculptingtable" then
        return true
    end

    local name = recipe.name
    local product = recipe.product
    if StringStartsWith(name, "chesspiece_") or StringStartsWith(product, "chesspiece_") then
        return true
    end

    return false
end

local function FindNearbySculptingTable(inst)
    if inst == nil or inst.GetPosition == nil or G.TheSim == nil then
        return nil
    end

    local pos = inst:GetPosition()
    local best_table = nil
    local best_distsq = nil

    for _, ent in pairs(G.TheSim:FindEntities(pos.x, 0, pos.z, 6, nil, UNSELECTABLE_TAGS)) do
        if ent ~= inst
            and IsValidEntity(ent)
            and ent.prefab == "sculptingtable"
            and not ent:HasTag("burnt") then

            local distsq = ent:GetPosition():DistSq(pos)
            if best_distsq == nil or distsq < best_distsq then
                best_distsq = distsq
                best_table = ent
            end
        end
    end

    return best_table
end

local function GetInventoryReplica(inst)
    return inst ~= nil and inst.replica ~= nil and inst.replica.inventory or nil
end

local function GetStackSize(item)
    if item == nil then
        return 0
    end

    local stackable = item.replica ~= nil and item.replica.stackable or nil
    if stackable ~= nil and stackable.StackSize ~= nil then
        local ok, size = SafePCall(function()
            return stackable:StackSize()
        end)
        if ok and size ~= nil then
            return size
        end
    end

    if item.components ~= nil and item.components.stackable ~= nil and item.components.stackable.StackSize ~= nil then
        local ok, size = SafePCall(function()
            return item.components.stackable:StackSize()
        end)
        if ok and size ~= nil then
            return size
        end
    end

    return 1
end

local function ForEachContainerItem(container, fn)
    if container == nil or fn == nil then
        return nil
    end

    if container.GetItems ~= nil then
        local ok, items = SafePCall(function()
            return container:GetItems()
        end)
        if ok and items ~= nil then
            for slot, item in pairs(items) do
                local result = fn(item, container, slot)
                if result ~= nil then
                    return result
                end
            end
        end
    end

    if container.GetNumSlots ~= nil and container.GetItemInSlot ~= nil then
        local ok, slots = SafePCall(function()
            return container:GetNumSlots()
        end)
        if ok and slots ~= nil then
            for slot = 1, slots do
                local item = container:GetItemInSlot(slot)
                local result = fn(item, container, slot)
                if result ~= nil then
                    return result
                end
            end
        end
    end

    return nil
end

local function ForEachInventoryItem(inst, fn)
    local inventory = GetInventoryReplica(inst)
    if inventory == nil or fn == nil then
        return nil
    end

    local active_item = inventory.GetActiveItem ~= nil and inventory:GetActiveItem() or nil
    local result = fn(active_item, inventory, "active")
    if result ~= nil then
        return result
    end

    result = ForEachContainerItem(inventory, fn)
    if result ~= nil then
        return result
    end

    local equipslots = SafeRawGet(G, "EQUIPSLOTS")
    local body_item = equipslots ~= nil and equipslots.BODY ~= nil and inventory.GetEquippedItem ~= nil and inventory:GetEquippedItem(equipslots.BODY) or nil
    local backpack = body_item ~= nil and body_item.replica ~= nil and body_item.replica.container or nil
    result = ForEachContainerItem(backpack, fn)
    if result ~= nil then
        return result
    end

    return nil
end

local function CountInventoryPrefab(inst, prefab)
    local count = 0
    ForEachInventoryItem(inst, function(item)
        if item ~= nil and item.prefab == prefab then
            count = count + GetStackSize(item)
        end
        return nil
    end)
    return count
end

local function IsSculptBasePrefab(prefab)
    return prefab == "marble" or prefab == "cutstone"
end

local function FindSculptBasePrefab(inst)
    local marble_count = CountInventoryPrefab(inst, "marble")
    if marble_count > 0 then
        return "marble"
    end

    local cutstone_count = CountInventoryPrefab(inst, "cutstone")
    if cutstone_count > 0 then
        return "cutstone"
    end

    return nil
end

local function ReturnActiveItem(inst)
    local inventory = GetInventoryReplica(inst)
    if inventory ~= nil and inventory.ReturnActiveItem ~= nil then
        SafePCall(function()
            inventory:ReturnActiveItem()
        end)
    end
end

local function EnsureActiveSculptBaseItem(aq, inst)
    local inventory = GetInventoryReplica(inst)
    if inventory == nil then
        return nil, "无法读取物品栏"
    end

    local active_item = inventory.GetActiveItem ~= nil and inventory:GetActiveItem() or nil
    if active_item ~= nil then
        if IsSculptBasePrefab(active_item.prefab) then
            return active_item
        end
        return nil, "请先放下手上的物品"
    end

    local base_prefab = FindSculptBasePrefab(inst)
    if base_prefab == nil then
        return nil, "缺少 marble 或 cutstone"
    end

    if aq ~= nil and aq.GetNewActiveItem ~= nil then
        local item = aq:GetNewActiveItem(base_prefab)
        if item ~= nil then
            return item
        end
    end

    return ForEachInventoryItem(inst, function(item)
        if item ~= nil and item.prefab == base_prefab then
            return item
        end
        return nil
    end), nil
end

local function CanContinueSculptQueue(inst, table_ent)
    return inst ~= nil
        and inst.IsValid ~= nil
        and inst:IsValid()
        and not inst:HasTag("playerghost")
        and IsValidEntity(table_ent)
end

local function WaitUntilSculpt(fn, timeout, inst, table_ent)
    if fn == nil then
        return false
    end

    local start_time = G.GetTime ~= nil and G.GetTime() or 0
    repeat
        if fn() then
            return true
        end

        if not CanContinueSculptQueue(inst, table_ent) then
            return false
        end

        if G.Sleep == nil then
            return false
        end
        G.Sleep(0.1)
    until (G.GetTime ~= nil and G.GetTime() or 0) - start_time >= timeout

    return fn()
end

local function WaitForBuilderCanMake(builder, recipe, inst, table_ent, timeout)
    return WaitUntilSculpt(function()
        return CanBuilderMakeRecipe(builder, recipe)
    end, timeout or 3, inst, table_ent)
end

local function GetControlValueByNames(names)
    if names == nil then
        return nil
    end

    for _, name in ipairs(names) do
        local value = SafeRawGet(G, name)
        if value ~= nil then
            return value
        end
    end

    return nil
end

local function PressNativeOnControl(pc, control)
    if pc == nil or control == nil then
        return false
    end

    local fn = pc._aq_old_OnControl or pc.OnControl
    if fn == nil then
        return false
    end

    local old_force = pc._aq_force_native_oncontrol
    pc._aq_force_native_oncontrol = true

    local ok_down = SafePCall(function()
        return fn(pc, control, true)
    end)

    if G.Sleep ~= nil then
        G.Sleep(0.05)
    end

    SafePCall(function()
        return fn(pc, control, false)
    end)

    pc._aq_force_native_oncontrol = old_force

    if ok_down and G.Sleep ~= nil then
        G.Sleep(0.25)
    end

    return ok_down == true
end

local function TryCallCraftingOpenMethods(pc)
    local inst = pc ~= nil and pc.inst or nil
    local hud = inst ~= nil and inst.HUD or nil
    local controls = hud ~= nil and hud.controls or nil
    local craftingmenu = controls ~= nil and controls.craftingmenu or nil

    local objects = {
        pc,
        hud,
        controls,
        craftingmenu,
        craftingmenu ~= nil and craftingmenu.crafting_hud or nil,
        craftingmenu ~= nil and craftingmenu.craftingmenu or nil,
        craftingmenu ~= nil and craftingmenu.owner or nil,
    }

    local method_names = {
        -- 不同版本/不同手柄 UI mod 的命名差异较大，因此这里做多名称安全尝试。
        -- 这些方法只用于打开制作 UI，不再对陶轮目标执行 TAKE/HARVEST 类世界动作。
        "DoControllerOpenCrafting",
        "OpenControllerCrafting",
        "OpenControllerCraftingMenu",
        "ToggleControllerCrafting",
        "OpenCrafting",
        "OpenCraftingMenu",
        "ShowCrafting",
        "ShowCraftingMenu",
        "OpenCraftingAndInventory",
        "ShowCraftingAndInventory",
        "Open",
        "Show",
    }

    for _, obj in ipairs(objects) do
        if obj ~= nil then
            for _, method_name in ipairs(method_names) do
                local fn = obj[method_name]
                if type(fn) == "function" then
                    local ok = SafePCall(function()
                        return fn(obj)
                    end)
                    if ok and IsControllerCraftingMenuOpen(pc) then
                        return true
                    end

                    ok = SafePCall(function()
                        return fn(obj, true)
                    end)
                    if ok and IsControllerCraftingMenuOpen(pc) then
                        return true
                    end
                end
            end
        end
    end

    return IsControllerCraftingMenuOpen(pc)
end

local function PressNativeCraftingMenuButton(pc)
    -- v5：陶轮放入基底后，目标上的世界动作会优先变成“收回/采收基底”。
    -- 因此不要再调用 DoControllerActionButton(table)，否则会误走 TAKE/HARVEST。
    -- 改为模拟“打开制作栏/手柄制作 UI”的控制键，并配合多种 UI 方法兜底。
    local control_name_groups = {
        {"CONTROL_OPEN_CRAFTING", "CONTROL_CONTROLLER_OPEN_CRAFTING"},
        {"CONTROL_OPEN_INVENTORY"},
        {"CONTROL_MENU_MISC_1", "CONTROL_MENU_MISC_2"},
        {"CONTROL_CONTROLLER_ACTION", "CONTROL_ACTION"},
    }

    for _, names in ipairs(control_name_groups) do
        local control = GetControlValueByNames(names)
        if control ~= nil and PressNativeOnControl(pc, control) then
            if IsControllerCraftingMenuOpen(pc) then
                return true
            end
        end
    end

    return TryCallCraftingOpenMethods(pc)
end


local function PressNativeControllerActionButton(pc, target)
    -- 陶轮在放入 marble/cutstone 后，需要一次原生 A 键交互进入雕刻制作栏。
    -- 这里绕过本兼容层的左肩键+A 批量动作拦截，直接调用原版 DoControllerActionButton。
    if pc == nil then
        return false
    end

    local fn = pc._aq_old_DoControllerActionButton or pc.DoControllerActionButton
    if fn == nil then
        return false
    end

    local old_force = pc._aq_force_native_controller_action
    local old_target = pc.controller_target
    pc._aq_force_native_controller_action = true

    if target ~= nil then
        pc.controller_target = target
    end

    local ok = SafePCall(function()
        return fn(pc, target)
    end)

    pc.controller_target = old_target
    pc._aq_force_native_controller_action = old_force

    if ok and G.Sleep ~= nil then
        G.Sleep(0.25)
    end

    return ok == true
end

local function IsSculptingOpenAction(act)
    if act == nil or act.action == nil or G.ACTIONS == nil then
        return false
    end

    -- 陶轮放入 marble/cutstone 后，手柄提示为：A = 雕刻，B = 采收。
    -- 这里必须只允许 A/左键侧的“雕刻”动作通过，不能让 B/右键侧 TAKE/HARVEST 混进来。
    local draw_action = SafeRawGet(G.ACTIONS, "DRAW")
    local sculpt_action = SafeRawGet(G.ACTIONS, "SCULPT")
    local start_sculpt_action = SafeRawGet(G.ACTIONS, "START_SCULPTING")
    local interact_action = SafeRawGet(G.ACTIONS, "INTERACT_WITH")

    return (draw_action ~= nil and act.action == draw_action)
        or (sculpt_action ~= nil and act.action == sculpt_action)
        or (start_sculpt_action ~= nil and act.action == start_sculpt_action)
        or (interact_action ~= nil and act.action == interact_action)
end

local function TrySculptingOpenActionOnTable(aq, inst, table_ent)
    if aq == nil or aq.GetAction == nil or aq.SendActionAndWait == nil or not IsValidEntity(table_ent) then
        return false
    end

    -- 只取 A / 左键动作。用户实测此时 A 是“雕刻”，B 是“采收”；
    -- 因此这里绝不查询 rightclick=true，也不调用 DoControllerAltActionButton。
    local act, real_rightclick = aq:GetAction(table_ent, false)
    if act ~= nil and act.action ~= nil and real_rightclick ~= true and IsSculptingOpenAction(act) then
        aq:SendActionAndWait(act, false, table_ent)
        if G.Sleep ~= nil then
            -- 给陶轮 UI 一点时间从“基底已放入”切到“雕刻制作栏”。
            -- 太快调用 MakeRecipeFromMenu 时，客户端/服务器状态偶尔不同步，会出现“组件不可用”。
            G.Sleep(0.75)
        end
        return true
    end

    -- v7：这里不再直接构造 DRAW/SCULPT/INTERACT_WITH。
    -- 实测放入基底后已经存在 A=雕刻、B=采收两个目标动作；
    -- 如果跳过目标动作检测，硬塞一个 BufferedAction，服务器会短暂提示“错误：组件不可用”。
    -- 因此进入陶轮栏只允许使用 aq:GetAction(table, false) 真实读到的 A/左键动作。
    return false
end

local function EnterSculptingTableCraftingMenu(pc, aq, inst, table_ent, builder, recipe)
    -- v6：用户确认放入基底后，陶轮提示为 A=雕刻、B=采收。
    -- 因此这里改为直接执行陶轮的 A/左键“雕刻”动作，不再调用原生 DoControllerActionButton，
    -- 也不再尝试 rightclick=true，避免误触发 B 采收把基底取回来。
    if TrySculptingOpenActionOnTable(aq, inst, table_ent) then
        if WaitForBuilderCanMake(builder, recipe, inst, table_ent, 1.5) then
            return true
        end

        -- 部分手柄 UI 进入陶轮雕刻栏后，replica builder:CanBuild 不会马上刷新；
        -- 只要 A=雕刻动作已经发出，就允许后续 MakeRecipeFromMenu 继续尝试。
        return true
    end

    if IsControllerCraftingMenuOpen(pc) then
        return true
    end

    -- 只作为最后兜底：打开制作 UI，不执行陶轮目标动作。
    if PressNativeCraftingMenuButton(pc) then
        return true
    end

    if TryCallCraftingOpenMethods(pc) then
        return true
    end

    return CanBuilderMakeRecipe(builder, recipe)
end

local function GiveSculptBaseToTable(aq, inst, table_ent)
    if aq == nil or aq.SendActionAndWait == nil then
        return false, "行为队列不可用"
    end

    if G.BufferedAction == nil or G.ACTIONS == nil or G.ACTIONS.GIVE == nil then
        return false, "GIVE 动作不可用"
    end

    local item, reason = EnsureActiveSculptBaseItem(aq, inst)
    if item == nil then
        return false, reason or "缺少雕像基底"
    end

    -- GetNewActiveItem 会把整组材料拿到鼠标/手柄 active item 上。
    -- 这里重新读取一次 active item，避免 BufferedAction 用到背包槽里的旧引用，导致动作没有真正发出。
    local inventory = GetInventoryReplica(inst)
    local active_item = inventory ~= nil and inventory.GetActiveItem ~= nil and inventory:GetActiveItem() or nil
    if active_item ~= nil and IsSculptBasePrefab(active_item.prefab) then
        item = active_item
    end

    if item == nil or not IsSculptBasePrefab(item.prefab) then
        return false, "未能拿起 marble/cutstone"
    end

    local item_prefab = item.prefab
    local before_count = CountInventoryPrefab(inst, item_prefab)

    if inst.ClearBufferedAction ~= nil then
        inst:ClearBufferedAction()
    end

    local act = G.BufferedAction(inst, table_ent, G.ACTIONS.GIVE, item)
    if act == nil then
        ReturnActiveItem(inst)
        return false, "创建 GIVE 动作失败"
    end

    if act.options ~= nil then
        act.options.wholestack = false
    end

    aq:SendActionAndWait(act, false, table_ent)

    if G.Sleep ~= nil then
        G.Sleep(0.25)
    end

    -- 如果从一组材料里只给出去 1 个，剩余材料可能仍拿在 active item 上。
    -- v3 里曾用“active item 仍是 marble/cutstone”判定失败；
    -- 但实测陶轮已经收下基底时，手上仍可能拿着剩余同类材料，因此这里不能再把它当作失败。
    -- 后续会通过“进入陶轮雕刻栏 + CanBuild/制作是否成功”继续校验。
    local after_count = CountInventoryPrefab(inst, item_prefab)
    local after_active = inventory ~= nil and inventory.GetActiveItem ~= nil and inventory:GetActiveItem() or nil

    ReturnActiveItem(inst)

    if after_count < before_count then
        return true
    end

    -- 如果 active item 仍是同类材料，也先视为 GIVE 动作已经执行，继续进入陶轮栏。
    -- 若实际没有放入基底，下一步会在“陶轮配方仍不可制作”处停止，而不是误报 GIVE 失败。
    if after_active ~= nil and IsSculptBasePrefab(after_active.prefab) then
        return true
    end

    return true
end

local function IsSculptTakeAction(act)
    if act == nil or act.action == nil or G.ACTIONS == nil then
        return false
    end

    return act.action == G.ACTIONS.TAKEITEM
        or act.action == G.ACTIONS.HARVEST
        or act.action == G.ACTIONS.PICK
        or act.action == G.ACTIONS.PICKUP
end

local function IsExpectedSculptureTarget(ent, product_name)
    if not IsValidEntity(ent) then
        return false
    end

    if product_name ~= nil and ent.prefab == product_name then
        return true
    end

    if StringStartsWith(ent.prefab, "chesspiece_") then
        return true
    end

    return ent.HasTag ~= nil and (ent:HasTag("heavy") or ent:HasTag("statue") or ent:HasTag("sculpture"))
end

local function GetSculptTakeAction(aq, inst, table_ent, product_name)
    if aq == nil or aq.GetAction == nil then
        return nil, nil, nil
    end

    local act, rightclick = aq:GetAction(table_ent, false)
    if IsSculptTakeAction(act) then
        return act, rightclick, table_ent
    end

    act, rightclick = aq:GetAction(table_ent, true)
    if IsSculptTakeAction(act) then
        return act, rightclick, table_ent
    end

    if G.TheSim ~= nil and table_ent ~= nil and table_ent.GetPosition ~= nil then
        local pos = table_ent:GetPosition()
        for _, ent in pairs(G.TheSim:FindEntities(pos.x, 0, pos.z, 3, nil, UNSELECTABLE_TAGS)) do
            if ent ~= inst and IsExpectedSculptureTarget(ent, product_name) then
                act, rightclick = aq:GetAction(ent, false)
                if IsSculptTakeAction(act) then
                    return act, rightclick, ent
                end

                act, rightclick = aq:GetAction(ent, true)
                if IsSculptTakeAction(act) then
                    return act, rightclick, ent
                end
            end
        end
    end

    return nil, nil, nil
end

local function IsExpectedBodySculpture(item, product_name)
    if item == nil then
        return false
    end

    if product_name ~= nil and item.prefab == product_name then
        return true
    end

    if StringStartsWith(item.prefab, "chesspiece_") then
        return true
    end

    return item.HasTag ~= nil and item:HasTag("heavy")
end

local function GetBodySculpture(inst, product_name)
    local inventory = GetInventoryReplica(inst)
    local equipslots = SafeRawGet(G, "EQUIPSLOTS")
    if inventory == nil or equipslots == nil or equipslots.BODY == nil or inventory.GetEquippedItem == nil then
        return nil
    end

    local item = inventory:GetEquippedItem(equipslots.BODY)
    if IsExpectedBodySculpture(item, product_name) then
        return item
    end

    return nil
end

local function WaitForBodySculpture(inst, table_ent, product_name, timeout)
    local result = nil
    WaitUntilSculpt(function()
        result = GetBodySculpture(inst, product_name)
        return result ~= nil
    end, timeout or 4, inst, table_ent)
    return result
end

local function DropBodySculpture(aq, inst, body_item, product_name, table_ent)
    if inst == nil then
        return false
    end

    body_item = body_item or GetBodySculpture(inst, product_name)
    if body_item == nil then
        -- BODY 槽已经没有雕像，视为已完成。
        return true
    end

    local function IsDropped()
        return GetBodySculpture(inst, product_name) == nil
    end

    local function WaitDropped(timeout)
        return WaitUntilSculpt(IsDropped, timeout or 1.5, inst, table_ent)
    end

    -- 测试版 v0.8.5-sculpt-drop-delay-test：
    -- 陶轮雕像收取后位于 EQUIPSLOTS.BODY，不是鼠标/手柄 active item。
    -- 因此优先调用手柄/物品栏自身的“从物品格/装备格丢弃”接口，
    -- 成功标准改为 BODY 槽确实清空，避免动作发送失败却继续计数。
    local playercontroller = inst.components ~= nil and inst.components.playercontroller or nil
    if playercontroller ~= nil and playercontroller.DoControllerDropItemFromInvTile ~= nil then
        for _, single in pairs({false, true}) do
            local ok = SafePCall(function()
                playercontroller:DoControllerDropItemFromInvTile(body_item, single)
            end)
            if ok and WaitDropped(1.6) then
                return true
            end
        end
    end

    local inventory = GetInventoryReplica(inst)
    if inventory ~= nil and inventory.DropItemFromInvTile ~= nil then
        for _, single in pairs({false, true}) do
            local ok = SafePCall(function()
                inventory:DropItemFromInvTile(body_item, single)
            end)
            if ok and WaitDropped(1.6) then
                return true
            end
        end
    end

    -- 兜底：仍保留 BufferedAction(DROP)，但 target 不再传 nil，
    -- 而是把 body_item 同时作为 target 和 invobject 传入。
    if aq ~= nil and aq.SendActionAndWait ~= nil
        and G.BufferedAction ~= nil and G.ACTIONS ~= nil and G.ACTIONS.DROP ~= nil then

        local pos = inst.GetPosition ~= nil and inst:GetPosition() or nil
        local act = G.BufferedAction(inst, body_item, G.ACTIONS.DROP, body_item, pos)
        if act ~= nil and act.options ~= nil then
            act.options.wholestack = false
        end

        aq:SendActionAndWait(act, false, body_item)
        if WaitDropped(2.0) then
            return true
        end
    end

    return IsDropped()
end

local function TryTakeSculptureFromTable(aq, inst, table_ent, product_name)
    local act, rightclick, target = GetSculptTakeAction(aq, inst, table_ent, product_name)
    if act == nil then
        local found = WaitUntilSculpt(function()
            act, rightclick, target = GetSculptTakeAction(aq, inst, table_ent, product_name)
            return act ~= nil
        end, 8, inst, table_ent)

        if not found or act == nil then
            return false
        end
    end

    aq:SendActionAndWait(act, rightclick == true, target)
    return true
end

local function TryControllerBatchSculpt(pc, builder, recipe, skin, aq)
    if pc == nil or pc.inst == nil or builder == nil or recipe == nil or not IsSculptureRecipe(recipe) then
        return false
    end

    local inst = pc.inst
    local table_ent = FindNearbySculptingTable(inst)
    if table_ent == nil then
        SayByPlayer(inst, Text("sculpt_no_table"))
        return true
    end

    if CountInventoryPrefab(inst, "rocks") < 2 then
        SayByPlayer(inst, Text("sculpt_no_rocks"))
        return true
    end

    if FindSculptBasePrefab(inst) == nil and GetBodySculpture(inst, recipe.product or recipe.name) == nil then
        SayByPlayer(inst, Text("sculpt_no_base"))
        return true
    end

    if aq == nil or aq.ClearActionThread == nil then
        return true
    end

    if aq.action_thread ~= nil then
        return true
    end

    RememberControllerCraftRecipe(pc, builder, recipe, skin)

    local product_name = recipe.product or recipe.name
    local count = 0
    local stop_reason = nil

    SayControllerTip(inst, "sculpt_start", Text("sculpt_start", {product = product_name}), 0.5)

    aq.action_thread = G.StartThread(function()
        if inst.ClearBufferedAction ~= nil then
            inst:ClearBufferedAction()
        end

        SayControllerTip(inst, "sculpt_check", Text("sculpt_check"), 0.5)

        while inst:IsValid() and not inst:HasTag("playerghost") do
            table_ent = FindNearbySculptingTable(inst)
            if table_ent == nil then
                stop_reason = "陶轮不可用，已停止"
                break
            end

            if CountInventoryPrefab(inst, "rocks") < 2 then
                stop_reason = "rocks 不足，已停止"
                break
            end

            local body_item = GetBodySculpture(inst, product_name)
            if body_item == nil then
                -- 陶轮雕像不能只依赖 builder:CanBuild。
                -- 手柄流程里即使材料满足，也必须先把 marble/cutstone GIVE 到陶轮，
                -- 再按 A 进入陶轮雕刻制作栏，最后 RT/MakeRecipeFromMenu 才会真正制作。
                local base_prefab = FindSculptBasePrefab(inst)
                if base_prefab ~= nil then
                    SayControllerTip(inst, "sculpt_give_base", Text("sculpt_give_base", {base = base_prefab}), 1.0)
                    local give_ok, reason = GiveSculptBaseToTable(aq, inst, table_ent)
                    if not give_ok then
                        stop_reason = reason or "给陶轮放入基底失败"
                        break
                    end

                    if G.Sleep ~= nil then
                        G.Sleep(0.2)
                    end
                elseif not CanBuilderMakeRecipe(builder, recipe) then
                    stop_reason = "marble/cutstone 不足，已停止"
                    break
                end

                SayControllerTip(inst, "sculpt_open_menu", Text("sculpt_open_menu"), 1.0)
                local entered_crafting = EnterSculptingTableCraftingMenu(pc, aq, inst, table_ent, builder, recipe)
                if not entered_crafting then
                    -- 这里不立刻停止：某些版本打开陶轮制作栏后，replica builder:CanBuild 不会及时刷新，
                    -- 但 MakeRecipeFromMenu 仍可能正常向服务器发送制作请求。
                    SayByPlayer(inst, Text("sculpt_direct_make"))
                else
                    -- v7：A=雕刻动作发出后，不要立刻 RT/Make。
                    -- 先等陶轮制作栏和 replica builder 状态刷新，避免首次无效制作提示“组件不可用”。
                    WaitForBuilderCanMake(builder, recipe, inst, table_ent, 1.2)
                    if G.Sleep ~= nil then
                        G.Sleep(0.15)
                    end
                end

                SayControllerTip(inst, "sculpt_make", Text("sculpt_make"), 1.0)
                local ok = SafePCall(function()
                    builder:MakeRecipeFromMenu(recipe, skin)
                end)
                if not ok then
                    stop_reason = "执行雕像制作失败"
                    break
                end

                if G.Sleep ~= nil then
                    G.Sleep(0.35)
                end

                SayControllerTip(inst, "sculpt_wait_take", Text("sculpt_wait_take"), 1.0)
                body_item = WaitForBodySculpture(inst, table_ent, product_name, 0.8)
                if body_item == nil then
                    if not TryTakeSculptureFromTable(aq, inst, table_ent, product_name) then
                        stop_reason = "未检测到可收取的雕像"
                        break
                    end

                    body_item = WaitForBodySculpture(inst, table_ent, product_name, 4)
                    if body_item == nil then
                        stop_reason = "未检测到背部雕像"
                        break
                    end
                end
            end

            SayControllerTip(inst, "sculpt_drop", Text("sculpt_drop"), 1.0)
            if not DropBodySculpture(aq, inst, body_item, product_name, table_ent) then
                stop_reason = "丢弃雕像失败：BODY槽仍有雕像"
                break
            end

            -- v0.8.5-sculpt-drop-delay-test：
            -- 丢下 BODY 槽雕像后，即使 GetBodySculpture() 已经返回 nil，
            -- 服务端/客户端仍可能还在刷新“解除背负、恢复陶轮交互”的状态。
            -- 这里额外等待一小段时间，避免下一轮 GIVE marble/cutstone 过早发出而被吞掉。
            if inst.ClearBufferedAction ~= nil then
                inst:ClearBufferedAction()
            end
            if G.Sleep ~= nil then
                G.Sleep(0.6)
            end

            count = count + 1
            SayControllerTip(inst, "sculpt_progress", Text("sculpt_progress", {count = count}), 1.5)

            if G.Sleep ~= nil then
                G.Sleep(aq.action_delay or 0.1)
            else
                break
            end
        end

        if count > 0 then
            SayByPlayer(inst, Text("sculpt_done", {product = product_name, count = count}))
        elseif stop_reason ~= nil then
            SayByPlayer(inst, stop_reason)
        end

        aq:ClearActionThread()
    end, CONTROLLER_CRAFT_THREAD_ID)

    return true
end

local function TryControllerBatchCraft(pc)
    if not ENABLE_BATCH_CRAFT then
        return false
    end

    if pc == nil or pc.inst == nil or not IsActualRightShoulderPressed() then
        return false
    end

    -- 不再限制必须在制作栏内触发。
    -- 当前手柄 mod 中，真正能被这里捕获到的 RT 可能出现在物品栏分支；
    -- v8：批量制作/陶轮批量雕像改为“实际右肩键 + RT”触发，避免占用手柄 mod 的旧 RB + RT 拿取功能。

    if pc.IsAOETargeting ~= nil and pc:IsAOETargeting() then
        return false
    end

    local now = G.GetTime ~= nil and G.GetTime() or 0
    if now - controller_craft_last_time < CONTROLLER_CRAFT_COOLDOWN then
        return true
    end
    controller_craft_last_time = now

    local inst = pc.inst
    local builder = PatchBuilderForCraftRecord(inst)
    if builder == nil then
        return false
    end

    local recipe, skin = GetControllerBatchCraftRecipe(pc, builder)
    if recipe ~= nil and recipe.name ~= nil then
        -- 行为学 mod 的核心做法是：制作时把 skin 作为第二个参数传给 MakeRecipeFromMenu。
        -- 这里在批量制作前再补一次皮肤兜底，防止只读到当前配方而没读到当前皮肤。
        skin = CleanRecipeSkin(recipe, skin)
            or CleanRecipeSkin(recipe, pc.placer_recipe_skin)
            or (controller_craft_last_skin_by_recipe ~= nil and controller_craft_last_skin_by_recipe[recipe.name] or nil)
    end

    if recipe == nil or recipe.name == nil then
        SayControllerTip(inst, "craft_no_recipe", Text("craft_no_recipe"), 1.0)
        return true
    end

    local aq = inst.components ~= nil and inst.components.actionqueuer or nil
    if aq == nil or aq.ClearActionThread == nil then
        return false
    end

    -- 陶轮雕像配方不走普通 MakeRecipeFromMenu 连续循环，改走“检测陶轮 → 制作/收取 → 背部丢弃”的状态机。
    if TryControllerBatchSculpt(pc, builder, recipe, skin, aq) then
        return true
    end

    if recipe.placer ~= nil then
        -- 建筑/放置类配方不在这里批量制作，避免一键进入大量放置状态。
        SayControllerTip(inst, "craft_placer_recipe", Text("craft_placer_recipe"), 1.0)
        return false
    end

    if not CanBuilderMakeRecipe(builder, recipe) then
        SayControllerTip(inst, "craft_cannot_make", Text("craft_cannot_make"), 1.0)
        return false
    end

    if aq.action_thread ~= nil then
        return true
    end

    RememberControllerCraftRecipe(pc, builder, recipe, skin)

    local product_name = recipe.product or recipe.name

    -- 普通批量制作不再统计“已制作数量”。
    -- 原数字实际只是客户端发送 MakeRecipeFromMenu 请求的次数，不等于服务器确认的真实制作数量；
    -- 在客户端材料状态刷新较慢时会出现 1、16、31、46 这种虚高数字，甚至很快触达计数上限。
    -- 因此这里只在开始时提示一次，循环仍然按材料/配方是否可制作自然结束，不额外限制数量。
    SayControllerTip(inst, "craft_start", Text("craft_start", {product = product_name}), 0.5)

    aq.action_thread = G.StartThread(function()
        if inst.ClearBufferedAction ~= nil then
            inst:ClearBufferedAction()
        end

        while inst:IsValid() and CanBuilderMakeRecipe(builder, recipe) do
            builder:MakeRecipeFromMenu(recipe, skin)

            if G.Sleep ~= nil then
                G.Sleep(aq.action_delay or 0.1)
            else
                break
            end
        end

        aq:ClearActionThread()
    end, CONTROLLER_CRAFT_THREAD_ID)

    return true
end

local function TryControllerBatchCraftControl(pc, control, down)
    if not ENABLE_BATCH_CRAFT then
        return false
    end

    if not down or pc == nil or pc.inst == nil then
        return false
    end

    -- 每次收到手柄控制时都尝试刷新当前配方；
    -- 如果当前界面读不到配方，则依靠 builder hook 在普通制作时刷新 last_recipe。
    RecordCurrentCraftingMenuRecipe(pc)

    if not IsControllerBuildControl(control) then
        return false
    end

    return TryControllerBatchCraft(pc)
end

return
{
    PatchBuilderForCraftRecord = PatchBuilderForCraftRecord,
    TryControl = TryControllerBatchCraftControl,
}
end

return MakeControllerBatchCraft
