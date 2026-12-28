local function MakeShowMeBridge(deps)
local G = deps.G
local ENABLE_SHOWME_BRIDGE = deps.ENABLE_SHOWME_BRIDGE
local ENABLE_SHOWME_BRIDGE_DEBUG = deps.ENABLE_SHOWME_BRIDGE_DEBUG
local SHOWME_INVENTORY_Y_OFFSET = deps.SHOWME_INVENTORY_Y_OFFSET or 0
local SHOWME_WORLD_Y_OFFSET = deps.SHOWME_WORLD_Y_OFFSET or 0
local AddClassPostConstruct = deps.AddClassPostConstruct
local AddPlayerPostInit = deps.AddPlayerPostInit
local SafePCall = deps.SafePCall
local IsControllerCraftingMenuOpen = deps.IsControllerCraftingMenuOpen
local NoteControllerActivity = deps.NoteControllerActivity
local IsControllerActive = deps.IsControllerActive

local UPDATE_PERIOD = 0.12
local REQUEST_PERIOD = 1.0
local GLOBAL_REQUEST_SPACING = 0.25
local MAX_PARENT_DEPTH = 12
local LOG_PERIOD = 2.0
local INVENTORY_MAX_DISPLAY_LINES = 4
local WORLD_MAX_DISPLAY_LINES = 6
local INVENTORY_TEXT_WIDTH = 1000
local INVENTORY_TEXT_LINE_HEIGHT = 28
local INVENTORY_TEXT_BOTTOM_MARGIN = 44
local WORLD_TEXT_WIDTH = 780
local WORLD_TEXT_SIZE = 30
local WORLD_TEXT_LINE_HEIGHT = 36
local WORLD_TEXT_BOTTOM_MARGIN = 16

local bridge =
{
    player = nil,
    controls = nil,
    text = nil,
    current_target = nil,
    current_guid = nil,
    last_request_time = 0,
    last_packed = nil,
    last_display = nil,
    world_target = nil,
    world_guid = nil,
    world_last_request_time = 0,
    world_last_packed = nil,
    world_last_display = nil,
    world_widget = nil,
    last_any_request_time = 0,
    reverse_data = nil,
    showme_env = nil,
    focused_item = nil,
    focused_tile = nil,
    text_parent = nil,
    current_source = nil,
    world_source = nil,
    debug_status = "init",
    last_log_time = 0,
    last_log_message = nil,
    env_logged = false,
}

local function Log(message, force)
    if not ENABLE_SHOWME_BRIDGE_DEBUG then
        return
    end

    local now = G.GetTime ~= nil and G.GetTime() or 0
    if force or message ~= bridge.last_log_message or now - bridge.last_log_time >= LOG_PERIOD then
        bridge.last_log_time = now
        bridge.last_log_message = message
        print("[AQ ShowMe] " .. tostring(message))
    end
end

local function GetTime()
    return G.GetTime ~= nil and G.GetTime() or 0
end

local function IsValidEntity(ent)
    return ent ~= nil
        and ent.GUID ~= nil
        and ent.IsValid ~= nil
        and ent:IsValid()
end

local function TryCallNoArgMethod(obj, method_name)
    local fn = obj ~= nil and obj[method_name] or nil
    if type(fn) ~= "function" then
        return nil
    end

    local ok, result = SafePCall(function()
        return fn(obj)
    end)
    return ok and result or nil
end

local function IsWorldEntity(ent)
    return IsValidEntity(ent)
        and ent ~= bridge.player
        and ent ~= G.ThePlayer
        and (ent.HasTag == nil or not ent:HasTag("INLIMBO"))
        and (ent.HasTag == nil or not ent:HasTag("NOCLICK"))
end

local function FindShowMeEnvironment()
    local env = bridge.showme_env
    if env ~= nil
        and type(G.rawget(env, "MY_DATA")) == "table"
        and G.rawget(env, "SHOWME_STRINGS") ~= nil then

        return env
    end

    local mod_manager = G.ModManager
    local mods = mod_manager ~= nil and mod_manager.mods or nil
    if type(mods) ~= "table" then
        return nil
    end

    for _, mod_env in pairs(mods) do
        if type(mod_env) == "table"
            and G.rawget(mod_env, "SHOWME_STRINGS") ~= nil
            and type(G.rawget(mod_env, "MY_DATA")) == "table" then

            bridge.showme_env = mod_env
            bridge.reverse_data = nil
            if not bridge.env_logged then
                bridge.env_logged = true
                Log("found ShowMe environment", true)
            end
            return mod_env
        end
    end

    return nil
end

local function IsShowMeAvailable()
    return ENABLE_SHOWME_BRIDGE
        and G.MOD_RPC ~= nil
        and G.MOD_RPC.ShowMeSHint ~= nil
        and G.MOD_RPC.ShowMeSHint.Hint ~= nil
        and G.SendModRPCToServer ~= nil
        and FindShowMeEnvironment() ~= nil
end

local function BuildReverseData()
    local showme_env = FindShowMeEnvironment()
    local my_data = showme_env ~= nil and G.rawget(showme_env, "MY_DATA") or nil
    if type(my_data) ~= "table" then
        return nil
    end

    local reverse = {}
    for _, data in pairs(my_data) do
        if type(data) == "table" and data.sym ~= nil then
            reverse[data.sym] = data
        end
    end
    return reverse
end

local function SplitPackedData(str, div)
    local pos = 1
    local arr = {}
    while true do
        local start_pos, end_pos = string.find(str, div, pos, true)
        if start_pos == nil then
            table.insert(arr, string.sub(str, pos))
            break
        end
        table.insert(arr, string.sub(str, pos, start_pos - 1))
        pos = end_pos + 1
    end
    return arr
end

-- Show Me 0.61.2 keeps its default formatter local to its mod environment.
-- Match that formatter while continuing to use MY_DATA's custom functions.
local function DefaultDisplayFallback(arr)
    if arr.data == nil then
        return arr.param_str
    end
    if arr.data.sign ~= nil and (tonumber(arr.param[1]) or -1) >= 0 then
        arr.param[1] = "+" .. tostring(arr.param[1])
    end
    local str = arr.data.desc .. " " .. tostring(arr.param[1])
    if arr.data.percent ~= nil then
        str = str .. "%"
    end
    return str
end

local function FormatPackedShowMeString(packed)
    if type(packed) ~= "string" or packed == "" then
        return nil
    end

    bridge.reverse_data = bridge.reverse_data or BuildReverseData()
    local reverse_data = bridge.reverse_data
    local showme_env = FindShowMeEnvironment()
    local default_display = showme_env ~= nil and G.rawget(showme_env, "CallDefaultDisplayFn") or nil
    if type(reverse_data) ~= "table" then
        return nil
    end
    if type(default_display) ~= "function" then
        default_display = DefaultDisplayFallback
    end

    local lines = {}
    for _, entry in ipairs(SplitPackedData(packed, "\2")) do
        if entry ~= "" then
            -- New releases use ?<id>:; older releases use a single byte.
            -- Raw text still starts with @ in both formats.
            local sym = string.match(entry, "^%?%d+:") or string.sub(entry, 1, 1)
            local param_str = string.sub(entry, #sym + 1)
            local data = reverse_data[sym]
            local arr = {data = data, param = SplitPackedData(param_str, ","), param_str = param_str}
            local line = nil

            if data ~= nil and data.hidden ~= nil then
                line = nil
            elseif data ~= nil and type(data.fn) == "function" then
                local ok, result = SafePCall(function()
                    return data.fn(arr)
                end)
                line = ok and result or nil
            else
                local ok, result = SafePCall(function()
                    return default_display(arr)
                end)
                line = ok and result or nil
            end

            if type(line) == "string" and line ~= "" then
                table.insert(lines, line)
            end
        end
    end

    if #lines <= 0 then
        return nil
    end

    return table.concat(lines, "\n")
end

local function GetInventoryBar()
    return bridge.controls ~= nil and bridge.controls.inv or nil
end

local function GetTextParent()
    local inv = GetInventoryBar()
    return inv ~= nil and inv.actionstring or bridge.controls
end

local function EnsureTextWidget()
    local parent = GetTextParent()
    if bridge.text ~= nil and bridge.text_parent == parent then
        return bridge.text
    end

    if bridge.text ~= nil then
        bridge.text:Hide()
        bridge.text = nil
        bridge.text_parent = nil
    end

    if parent == nil then
        return nil
    end

    local Text = G.require ~= nil and G.require("widgets/text") or nil
    if Text == nil then
        return nil
    end

    local text = parent:AddChild(Text(G.UIFONT, 24, ""))
    text:SetPosition(0, 72, 0)
    if text.SetRegionSize ~= nil then
        text:SetRegionSize(INVENTORY_TEXT_WIDTH, INVENTORY_TEXT_LINE_HEIGHT)
    end
    if text.SetHAlign ~= nil then
        text:SetHAlign(G.ANCHOR_MIDDLE)
    end
    if text.SetVAlign ~= nil then
        text:SetVAlign(G.ANCHOR_MIDDLE)
    end
    if text.SetColour ~= nil then
        text:SetColour(1, 1, 1, 0.95)
    end
    if text.EnableWordWrap ~= nil then
        text:EnableWordWrap(true)
    end
    if text.SetClickable ~= nil then
        text:SetClickable(false)
    end
    text:Hide()

    bridge.text = text
    bridge.text_parent = parent
    return text
end

local function TrimDisplayText(str, max_lines)
    if type(str) ~= "string" or str == "" then
        return nil
    end

    max_lines = max_lines or INVENTORY_MAX_DISPLAY_LINES
    local lines = {}
    local count = 0
    for line in string.gmatch(str .. "\n", "([^\n]*)\n") do
        if line ~= "" then
            count = count + 1
            if #lines < max_lines then
                table.insert(lines, line)
            end
        end
    end

    if #lines <= 0 then
        return nil
    end

    if count > max_lines then
        lines[max_lines] = "..."
    end

    return table.concat(lines, "\n"), #lines
end

local function GetWidgetY(widget)
    if widget == nil then
        return 0
    end

    if widget.GetPosition ~= nil then
        local ok, pos = SafePCall(function()
            return widget:GetPosition()
        end)
        if ok and pos ~= nil and pos.y ~= nil then
            return pos.y
        end
    end

    local pos = widget.pos or widget.position
    return pos ~= nil and pos.y or 0
end

local function LayoutInventoryText(text, line_count)
    local inv = GetInventoryBar()
    local parent = GetTextParent()
    local height = INVENTORY_TEXT_LINE_HEIGHT * (line_count or 1)

    if text.SetRegionSize ~= nil then
        text:SetRegionSize(INVENTORY_TEXT_WIDTH, height)
    end

    local anchor_y = inv ~= nil and GetWidgetY(inv.actionstringbody) or 0
    if parent == bridge.controls then
        anchor_y = -165
    end

    text:SetPosition(0, anchor_y + INVENTORY_TEXT_BOTTOM_MARGIN + height * 0.5 + SHOWME_INVENTORY_Y_OFFSET, 0)
end

local function ApplyInventoryTooltip(str)
    local inv = GetInventoryBar()
    if inv == nil or inv.actionstring == nil or inv.actionstringbody == nil then
        return false
    end

    local current = inv.actionstringbody:GetString()
    local base = inv._aq_showme_text_active and current == inv._aq_showme_combined
        and inv._aq_showme_base
        or current

    if inv._aq_showme_text_active then
        inv.actionstringbody:SetString(base)
        inv._aq_showme_text_active = false
        inv._aq_showme_base = nil
        inv._aq_showme_combined = nil
    end

    return true
end

local function ClearFollowTooltip(widget)
    if widget ~= nil and widget._aq_showme_text_widget ~= nil then
        widget._aq_showme_text_widget:Hide()
        widget._aq_showme_text_widget:SetString("")
    end
end

local function CountTextLines(str)
    if type(str) ~= "string" or str == "" then
        return 0
    end

    local count = 0
    for line in string.gmatch(str .. "\n", "([^\n]*)\n") do
        if line ~= "" then
            count = count + 1
        end
    end

    return count
end

local function EnsureFollowTextWidget(widget)
    if widget == nil then
        return nil
    end

    if widget._aq_showme_text_widget ~= nil then
        return widget._aq_showme_text_widget
    end

    local Text = G.require ~= nil and G.require("widgets/text") or nil
    if Text == nil then
        return nil
    end

    local text = widget:AddChild(Text(G.UIFONT, WORLD_TEXT_SIZE, ""))
    if text.SetRegionSize ~= nil then
        text:SetRegionSize(WORLD_TEXT_WIDTH, WORLD_TEXT_LINE_HEIGHT)
    end
    if text.SetHAlign ~= nil then
        text:SetHAlign(G.ANCHOR_MIDDLE)
    end
    if text.SetVAlign ~= nil then
        text:SetVAlign(G.ANCHOR_MIDDLE)
    end
    if text.SetColour ~= nil then
        text:SetColour(1, 1, 1, 0.95)
    end
    if text.EnableWordWrap ~= nil then
        text:EnableWordWrap(true)
    end
    if text.SetClickable ~= nil then
        text:SetClickable(false)
    end
    text:Hide()

    widget._aq_showme_text_widget = text
    return text
end

local function ApplyFollowTooltip(widget, target, str)
    if widget == nil or widget.text == nil or not IsWorldEntity(target) then
        return false
    end

    if bridge.world_widget ~= nil and bridge.world_widget ~= widget then
        ClearFollowTooltip(bridge.world_widget)
    end

    if type(str) ~= "string" or str == "" then
        ClearFollowTooltip(widget)
        if bridge.world_widget == widget then
            bridge.world_widget = nil
        end
        return true
    end

    local display, line_count = TrimDisplayText(str, WORLD_MAX_DISPLAY_LINES)
    local text = EnsureFollowTextWidget(widget)
    if text == nil or display == nil then
        return false
    end

    local height = WORLD_TEXT_LINE_HEIGHT * (line_count or 1)
    if text.SetRegionSize ~= nil then
        text:SetRegionSize(WORLD_TEXT_WIDTH, height)
    end

    local base_lines = CountTextLines(widget.text:GetString())
    local base_height = WORLD_TEXT_LINE_HEIGHT * (base_lines > 0 and base_lines or 1)
    local offset_y = WORLD_TEXT_BOTTOM_MARGIN + base_height * 0.5 + height * 0.5 + SHOWME_WORLD_Y_OFFSET
    text:SetPosition(0, offset_y, 0)
    text:SetString(display)
    text:Show()

    bridge.world_widget = widget
    widget:Show()
    return true
end

local function ApplyWorldTooltip(str, target)
    if not IsWorldEntity(target) then
        ClearFollowTooltip(bridge.world_widget)
        bridge.world_widget = nil
        return false
    end

    local controls = bridge.controls
    if controls == nil then
        ClearFollowTooltip(bridge.world_widget)
        bridge.world_widget = nil
        return false
    end

    local widgets =
    {
        controls.playeractionhint,
        controls.groundactionhint,
        controls.attackhint,
    }

    for _, widget in ipairs(widgets) do
        if widget ~= nil and widget.target == target and widget.shown then
            return ApplyFollowTooltip(widget, target, str)
        end
    end

    ClearFollowTooltip(bridge.world_widget)
    bridge.world_widget = nil
    return false
end

local function ShowText(str)
    ApplyInventoryTooltip(nil)

    local text = EnsureTextWidget()
    if text == nil then
        return
    end

    local display, line_count = TrimDisplayText(str, INVENTORY_MAX_DISPLAY_LINES)
    if display == nil then
        text:Hide()
        text:SetString("")
        return
    end

    LayoutInventoryText(text, line_count)
    text:SetString(display)
    local inv = GetInventoryBar()
    if inv ~= nil and bridge.text_parent == inv.actionstring then
        if inv.actionstringtime ~= nil then
            inv.actionstringtime = 10
        end
        inv.actionstring:Show()
    end
    text:Show()
end

local function SetDebugStatus(status)
    bridge.debug_status = status
end

local function ShowDebugText(target, packed)
    if not ENABLE_SHOWME_BRIDGE_DEBUG then
        return
    end

    local showme_env = FindShowMeEnvironment()
    local classified = G.ThePlayer ~= nil and G.ThePlayer.player_classified or nil
    local hint = classified ~= nil and classified.showme_hint2 or nil
    local parts =
    {
        "[AQ ShowMe]",
        "status=" .. tostring(bridge.debug_status),
        "controls=" .. tostring(bridge.controls ~= nil),
        "env=" .. tostring(showme_env ~= nil),
        "rpc=" .. tostring(G.MOD_RPC ~= nil and G.MOD_RPC.ShowMeSHint ~= nil and G.MOD_RPC.ShowMeSHint.Hint ~= nil),
        "target=" .. tostring(target ~= nil and target.prefab or nil) .. "#" .. tostring(target ~= nil and target.GUID or nil),
        "source=" .. tostring(bridge.current_source),
        "world=" .. tostring(bridge.world_target ~= nil and bridge.world_target.prefab or nil) .. "#" .. tostring(bridge.world_target ~= nil and bridge.world_target.GUID or nil),
        "world_source=" .. tostring(bridge.world_source),
        "focused=" .. tostring(bridge.focused_item ~= nil and bridge.focused_item.prefab or nil),
        "hint=" .. tostring(type(hint) == "string" and #hint or nil),
        "packed=" .. tostring(type(packed) == "string" and #packed or nil),
        "display=" .. tostring(type(bridge.last_display) == "string" and #bridge.last_display or nil),
        "world_display=" .. tostring(type(bridge.world_last_display) == "string" and #bridge.world_last_display or nil),
    }

    ShowText(table.concat(parts, "\n"))
end

local function ExtractItemFromWidget(widget, depth, visited)
    if widget == nil or depth > MAX_PARENT_DEPTH then
        return nil
    end

    visited = visited or {}
    if visited[widget] then
        return nil
    end
    visited[widget] = true

    local candidates =
    {
        widget.item,
        widget.tile ~= nil and widget.tile.item or nil,
        widget.inv_item,
        widget.focused_item,
        widget.selected_item,
    }

    for _, ent in ipairs(candidates) do
        if IsValidEntity(ent) then
            return ent
        end
    end

    if widget.parent ~= nil then
        local ent = ExtractItemFromWidget(widget.parent, depth + 1, visited)
        if ent ~= nil then
            return ent
        end
    end

    local nested =
    {
        widget.focus,
        widget._focus,
        widget.focused,
        widget.selected,
    }

    for _, child in ipairs(nested) do
        if type(child) == "table" then
            local ent = ExtractItemFromWidget(child, depth + 1, visited)
            if ent ~= nil then
                return ent
            end
        end
    end

    return nil
end

local function GetFocusedWidget()
    if G.TheFrontEnd ~= nil and G.TheFrontEnd.GetFocusWidget ~= nil then
        local ok, widget = SafePCall(function()
            return G.TheFrontEnd:GetFocusWidget()
        end)
        if ok and widget ~= nil then
            return widget
        end
    end

    local screen = G.TheFrontEnd ~= nil and G.TheFrontEnd.GetActiveScreen ~= nil and G.TheFrontEnd:GetActiveScreen() or nil
    if screen ~= nil then
        if screen.GetFocus ~= nil then
            local ok, widget = SafePCall(function()
                return screen:GetFocus()
            end)
            if ok and widget ~= nil then
                return widget
            end
        end
        return screen.focus or screen._focus or screen.focused_widget
    end

    return nil
end

local function GetItemFromSlot(slot)
    return slot ~= nil
        and slot.tile ~= nil
        and IsValidEntity(slot.tile.item)
        and slot.tile.item
        or nil
end

local function GetActiveItem(player)
    local inventory = player ~= nil and player.replica ~= nil and player.replica.inventory or nil
    if inventory ~= nil and inventory.GetActiveItem ~= nil then
        local ok, item = SafePCall(function()
            return inventory:GetActiveItem()
        end)
        if ok and IsValidEntity(item) then
            return item
        end
    end

    return nil
end

local function GetPlayerController()
    local player = bridge.player or G.ThePlayer
    return player ~= nil and player.components ~= nil and player.components.playercontroller or nil
end

local function IsCraftingOpen()
    if IsControllerCraftingMenuOpen == nil then
        return false
    end

    return IsControllerCraftingMenuOpen(GetPlayerController()) == true
end

local function IsWidgetDescendantOf(widget, root)
    if widget == nil or root == nil then
        return false
    end

    local cur = widget
    local depth = 0
    while cur ~= nil and depth < MAX_PARENT_DEPTH do
        if cur == root then
            return true
        end
        cur = cur.parent
        depth = depth + 1
    end

    return false
end

local function IsCraftingFocused()
    local controls = bridge.controls
    local craftingmenu = controls ~= nil and controls.craftingmenu or nil
    if craftingmenu == nil then
        return false
    end

    return IsWidgetDescendantOf(GetFocusedWidget(), craftingmenu)
end

local function ShouldHideForCrafting()
    return IsCraftingOpen() and IsCraftingFocused()
end

local function ClearInventoryState()
    bridge.current_target = nil
    bridge.current_guid = nil
    bridge.last_packed = nil
    bridge.last_display = nil
    bridge.current_source = nil
    ShowText(nil)
end

local function ClearWorldState()
    bridge.world_target = nil
    bridge.world_guid = nil
    bridge.world_last_packed = nil
    bridge.world_last_display = nil
    bridge.world_source = nil
    ApplyWorldTooltip(nil, nil)
end

local function GetControllerWorldTarget()
    local pc = GetPlayerController()
    if pc ~= nil then
        local candidates =
        {
            {target = TryCallNoArgMethod(pc, "GetControllerInspectTarget"), source = "GetControllerInspectTarget"},
            {target = TryCallNoArgMethod(pc, "GetInspectTarget"), source = "GetInspectTarget"},
            {target = pc.controller_inspect_target, source = "controller_inspect_target"},
            {target = TryCallNoArgMethod(pc, "GetControllerTarget"), source = "GetControllerTarget"},
            {target = pc.controller_target, source = "controller_target"},
            {target = TryCallNoArgMethod(pc, "GetControllerAltTarget"), source = "GetControllerAltTarget"},
            {target = pc.controller_alt_target, source = "controller_alt_target"},
        }

        for _, entry in ipairs(candidates) do
            if IsWorldEntity(entry.target) then
                bridge.world_source = entry.source
                return entry.target
            end
        end
    end

    local controls = bridge.controls
    if controls ~= nil then
        local widgets =
        {
            {widget = controls.playeractionhint, source = "playeractionhint"},
            {widget = controls.groundactionhint, source = "groundactionhint"},
            {widget = controls.attackhint, source = "attackhint"},
        }
        for _, entry in ipairs(widgets) do
            local widget = entry.widget
            if widget ~= nil and widget.shown and IsWorldEntity(widget.target) then
                bridge.world_source = entry.source
                return widget.target
            end
        end
    end

    bridge.world_source = nil
    return nil
end

local function GetInventoryCursorItem()
    local inv = GetInventoryBar()
    if inv == nil then
        return nil
    end

    if inv.GetCursorItem ~= nil then
        local ok, item = SafePCall(function()
            return inv:GetCursorItem()
        end)
        if ok and IsValidEntity(item) then
            return item
        end
    end

    return GetItemFromSlot(inv.active_slot)
end

local function GetSelectedItem()
    local inv = GetInventoryBar()
    local item = nil

    if inv ~= nil and inv.open then
        item = GetInventoryCursorItem()
        if IsValidEntity(item) then
            bridge.current_source = "inventory_open"
            return item
        end
    end

    item = GetInventoryCursorItem()
    if IsValidEntity(item) then
        bridge.current_source = "inventory_cursor"
        return item
    end

    if IsValidEntity(bridge.focused_item) then
        bridge.current_source = "focused_item"
        return bridge.focused_item
    end

    item = ExtractItemFromWidget(GetFocusedWidget(), 0)
    if IsValidEntity(item) then
        bridge.current_source = "focused_widget"
        return item
    end

    item = GetActiveItem(bridge.player)
    if IsValidEntity(item) then
        bridge.current_source = "active_item"
        return item
    end

    bridge.current_source = nil
    return nil
end

local function ReadPackedHintForTarget(target)
    local classified = G.ThePlayer ~= nil and G.ThePlayer.player_classified or nil
    local hint = classified ~= nil and classified.showme_hint2 or nil
    if type(hint) ~= "string" then
        return nil
    end

    local sep = string.find(hint, ";", 1, true)
    if sep == nil then
        return nil
    end

    local guid = tonumber(string.sub(hint, 1, sep - 1))
    if target == nil or guid ~= target.GUID then
        return nil
    end

    return string.sub(hint, sep + 1)
end

local function RequestShowMeHint(target)
    if target == nil then
        return
    end

    SafePCall(function()
        G.SendModRPCToServer(G.MOD_RPC.ShowMeSHint.Hint, target.GUID, target)
    end)
end

local function MaybeRequestShowMeHint(target, last_request_time, now)
    if target == nil
        or now - last_request_time < REQUEST_PERIOD
        or now - bridge.last_any_request_time < GLOBAL_REQUEST_SPACING then

        return false
    end

    bridge.last_any_request_time = now
    RequestShowMeHint(target)
    return true
end

local function UpdateInventoryTarget(target, now)
    if not IsValidEntity(target) then
        bridge.current_target = nil
        bridge.current_guid = nil
        bridge.last_packed = nil
        bridge.last_display = nil
        ShowText(nil)
        return
    end

    if bridge.current_guid ~= target.GUID then
        bridge.current_target = target
        bridge.current_guid = target.GUID
        bridge.last_request_time = 0
        bridge.last_packed = nil
        bridge.last_display = nil
        Log("inventory target " .. tostring(target.prefab) .. "#" .. tostring(target.GUID) .. " source=" .. tostring(bridge.current_source), true)
        ShowText(nil)
    end

    if MaybeRequestShowMeHint(target, bridge.last_request_time, now) then
        bridge.last_request_time = now
        Log("inventory request " .. tostring(target.prefab) .. "#" .. tostring(target.GUID))
    end

    local packed = ReadPackedHintForTarget(target)
    if packed ~= nil and packed ~= bridge.last_packed then
        bridge.last_packed = packed
        bridge.last_display = FormatPackedShowMeString(packed)
        Log("inventory hint packed=" .. tostring(#packed) .. " display=" .. tostring(bridge.last_display ~= nil and #bridge.last_display or nil), true)
    end

    ShowText(bridge.last_display)
end

local function UpdateWorldTarget(target, now)
    if not IsWorldEntity(target) then
        bridge.world_target = nil
        bridge.world_guid = nil
        bridge.world_last_packed = nil
        bridge.world_last_display = nil
        ApplyWorldTooltip(nil, nil)
        return
    end

    if bridge.world_guid ~= target.GUID then
        bridge.world_target = target
        bridge.world_guid = target.GUID
        bridge.world_last_request_time = 0
        bridge.world_last_packed = nil
        bridge.world_last_display = nil
        Log("world target " .. tostring(target.prefab) .. "#" .. tostring(target.GUID) .. " source=" .. tostring(bridge.world_source), true)
        ApplyWorldTooltip(nil, nil)
    end

    if MaybeRequestShowMeHint(target, bridge.world_last_request_time, now) then
        bridge.world_last_request_time = now
        Log("world request " .. tostring(target.prefab) .. "#" .. tostring(target.GUID))
    end

    local packed = ReadPackedHintForTarget(target)
    if packed ~= nil and packed ~= bridge.world_last_packed then
        bridge.world_last_packed = packed
        bridge.world_last_display = FormatPackedShowMeString(packed)
        Log("world hint packed=" .. tostring(#packed) .. " display=" .. tostring(bridge.world_last_display ~= nil and #bridge.world_last_display or nil), true)
    end

    ApplyWorldTooltip(bridge.world_last_display, target)
end

local function Update()
    if IsControllerActive ~= nil and not IsControllerActive() then
        SetDebugStatus("controller_inactive")
        ClearInventoryState()
        ClearWorldState()
        if ENABLE_SHOWME_BRIDGE_DEBUG then
            ShowDebugText(nil, nil)
        end
        return
    end

    if ShouldHideForCrafting() then
        SetDebugStatus("crafting_open")
        ClearInventoryState()
        ClearWorldState()
        if ENABLE_SHOWME_BRIDGE_DEBUG then
            ShowDebugText(nil, nil)
        end
        return
    end

    if not IsShowMeAvailable() then
        SetDebugStatus("showme_unavailable")
        Log("showme unavailable: env=" .. tostring(FindShowMeEnvironment() ~= nil)
            .. " rpc=" .. tostring(G.MOD_RPC ~= nil and G.MOD_RPC.ShowMeSHint ~= nil and G.MOD_RPC.ShowMeSHint.Hint ~= nil))
        ShowDebugText(nil, nil)
        if not ENABLE_SHOWME_BRIDGE_DEBUG then
            ShowText(nil)
        end
        return
    end

    local now = GetTime()
    local inventory_target = GetSelectedItem()
    local world_target = GetControllerWorldTarget()
    UpdateInventoryTarget(inventory_target, now)
    UpdateWorldTarget(world_target, now)

    local debug_target = world_target or inventory_target
    local debug_packed = world_target ~= nil and bridge.world_last_packed or bridge.last_packed
    if IsValidEntity(world_target) or IsValidEntity(inventory_target) then
        SetDebugStatus(IsValidEntity(world_target) and "world_target" or "inventory_target")
    else
        SetDebugStatus("no_target")
        Log("no target: controls=" .. tostring(bridge.controls ~= nil)
            .. " inv=" .. tostring(bridge.controls ~= nil and bridge.controls.inv ~= nil)
            .. " active_slot=" .. tostring(bridge.controls ~= nil and bridge.controls.inv ~= nil and bridge.controls.inv.active_slot ~= nil)
            .. " source=" .. tostring(bridge.current_source)
            .. " world_source=" .. tostring(bridge.world_source)
            .. " focused=" .. tostring(bridge.focused_item ~= nil and bridge.focused_item.prefab or nil))
    end

    if ENABLE_SHOWME_BRIDGE_DEBUG then
        ShowDebugText(debug_target, debug_packed)
    end
end

local function StartForPlayer(player)
    if not ENABLE_SHOWME_BRIDGE or player == nil or bridge.player ~= nil then
        return
    end

    bridge.player = player
    Log("start player " .. tostring(player.prefab), true)
    player:DoPeriodicTask(UPDATE_PERIOD, Update)
end

local function AttachControls(controls)
    bridge.controls = controls
    Log("controls attached owner=" .. tostring(controls ~= nil and controls.owner ~= nil and controls.owner.prefab or nil), true)
    EnsureTextWidget()
    if controls ~= nil and not controls._aq_showme_bridge_update_patched then
        controls._aq_showme_bridge_update_patched = true
        local old_OnUpdate = controls.OnUpdate
        if old_OnUpdate ~= nil then
            controls.OnUpdate = function(self, ...)
                local result = old_OnUpdate(self, ...)
                if self == bridge.controls
                    and (IsControllerActive == nil or IsControllerActive())
                    and not ShouldHideForCrafting() then
                    ApplyWorldTooltip(bridge.world_last_display, bridge.world_target)
                end
                return result
            end
        end
    end
    if controls ~= nil and controls.owner ~= nil then
        controls.owner:DoTaskInTime(0, function(owner)
            StartForPlayer(owner)
        end)
    end
end

local function NoteFocusedItem(item)
    local old_guid = bridge.focused_item ~= nil and bridge.focused_item.GUID or nil
    bridge.focused_item = IsValidEntity(item) and item or nil
    if bridge.focused_item ~= nil and bridge.focused_item.GUID ~= old_guid then
        if NoteControllerActivity ~= nil then
            NoteControllerActivity(true)
        end
        Log("focus item " .. tostring(bridge.focused_item.prefab) .. "#" .. tostring(bridge.focused_item.GUID), true)
    end
end

local function NoteFocusedTile(tile)
    bridge.focused_tile = tile
    NoteFocusedItem(tile ~= nil and tile.item or nil)
end

local function NoteInventoryCursorItem(inv)
    if inv == nil then
        return
    end

    local item = nil
    if inv.GetCursorItem ~= nil then
        local ok, result = SafePCall(function()
            return inv:GetCursorItem()
        end)
        item = ok and result or nil
    end
    if not IsValidEntity(item) then
        item = GetItemFromSlot(inv.active_slot)
    end

    NoteFocusedItem(item)
end

local function PatchInventoryBar(inv_class)
    if inv_class == nil or inv_class._aq_showme_bridge_patched then
        return
    end
    inv_class._aq_showme_bridge_patched = true

    local old_SelectSlot = inv_class.SelectSlot
    if old_SelectSlot ~= nil then
        inv_class.SelectSlot = function(self, slot, ...)
            local result = old_SelectSlot(self, slot, ...)
            NoteFocusedItem(GetItemFromSlot(slot))
            if bridge.controls == nil and self.owner ~= nil and self.owner.HUD ~= nil then
                bridge.controls = self.owner.HUD.controls
            end
            return result
        end
    end

    local old_UpdateCursorText = inv_class.UpdateCursorText
    if old_UpdateCursorText ~= nil then
        inv_class.UpdateCursorText = function(self, ...)
            NoteInventoryCursorItem(self)
            local result = old_UpdateCursorText(self, ...)
            if self == GetInventoryBar() then
                ShowText(bridge.last_display)
            end
            return result
        end
    end

    local old_UpdateCursor = inv_class.UpdateCursor
    if old_UpdateCursor ~= nil then
        inv_class.UpdateCursor = function(self, ...)
            local result = old_UpdateCursor(self, ...)
            NoteInventoryCursorItem(self)
            return result
        end
    end
end

local function PatchItemSlotFocus(slot_class)
    if slot_class == nil or slot_class._aq_showme_bridge_patched then
        return
    end
    slot_class._aq_showme_bridge_patched = true

    local old_OnGainFocus = slot_class.OnGainFocus
    slot_class.OnGainFocus = function(self, ...)
        NoteFocusedItem(GetItemFromSlot(self))
        if old_OnGainFocus ~= nil then
            return old_OnGainFocus(self, ...)
        end
    end

    local old_OnLoseFocus = slot_class.OnLoseFocus
    slot_class.OnLoseFocus = function(self, ...)
        local item = GetItemFromSlot(self)
        if item ~= nil and bridge.focused_item == item then
            bridge.focused_item = nil
        end
        if old_OnLoseFocus ~= nil then
            return old_OnLoseFocus(self, ...)
        end
    end

    local old_SetTile = slot_class.SetTile
    if old_SetTile ~= nil then
        slot_class.SetTile = function(self, tile, ...)
            local result = old_SetTile(self, tile, ...)
            if self.focus then
                NoteFocusedItem(GetItemFromSlot(self))
            end
            return result
        end
    end
end

local function PatchItemTileFocus(tile_class)
    if tile_class == nil or tile_class._aq_showme_bridge_patched then
        return
    end
    tile_class._aq_showme_bridge_patched = true

    local old_OnGainFocus = tile_class.OnGainFocus
    tile_class.OnGainFocus = function(self, ...)
        NoteFocusedTile(self)
        if old_OnGainFocus ~= nil then
            return old_OnGainFocus(self, ...)
        end
    end

    local old_OnLoseFocus = tile_class.OnLoseFocus
    tile_class.OnLoseFocus = function(self, ...)
        if self.item ~= nil and bridge.focused_item == self.item then
            bridge.focused_item = nil
            bridge.focused_tile = nil
        end
        if old_OnLoseFocus ~= nil then
            return old_OnLoseFocus(self, ...)
        end
    end
end

local function Install()
    if not ENABLE_SHOWME_BRIDGE then
        Log("disabled by config", true)
        return
    end

    Log("install", true)
    AddClassPostConstruct("widgets/controls", AttachControls)
    AddClassPostConstruct("widgets/inventorybar", PatchInventoryBar)
    AddClassPostConstruct("widgets/itemslot", PatchItemSlotFocus)
    AddClassPostConstruct("widgets/invslot", PatchItemSlotFocus)
    AddClassPostConstruct("widgets/itemtile", PatchItemTileFocus)
    AddPlayerPostInit(function(inst)
        inst:DoTaskInTime(0, function()
            if G.ThePlayer ~= nil and inst == G.ThePlayer then
                StartForPlayer(inst)
            end
        end)
    end)
end

Install()

return bridge
end

return MakeShowMeBridge
