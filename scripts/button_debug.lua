local function MakeControllerButtonDebug(deps)
local G = deps.G
local IsControllerButtonDebugEnabled = deps.IsControllerButtonDebugEnabled
local SafeRawGet = deps.SafeRawGet
local SafePCall = deps.SafePCall
local SayByPlayer = deps.SayByPlayer
local Text = deps.Text

local CONTROLLER_BUTTON_DEBUG_POLL_INTERVAL = 0.15
local controller_button_debug_value_to_dst_names = nil
local controller_button_debug_value_to_mod_names = nil
local controller_button_debug_last_signature = nil
local controller_button_debug_last_time = -999
local controller_button_debug_started = false

local CONTROLLER_BUTTON_DEBUG_FALLBACK_NAMES =
{
    -- 常见手柄/菜单/物品栏控制
    "CONTROL_CONTROLLER_ACTION",
    "CONTROL_CONTROLLER_ALTACTION",
    "CONTROL_ACCEPT",
    "CONTROL_CANCEL",
    "CONTROL_MENU_MISC_1",
    "CONTROL_MENU_MISC_2",
    "CONTROL_OPEN_INVENTORY",
    "CONTROL_OPEN_CRAFTING",
    "CONTROL_INVENTORY_EXAMINE",
    "CONTROL_INVENTORY_DROP",
    "CONTROL_INVENTORY_USEONSELF",
    "CONTROL_INVENTORY_USEONSCENE",
    "CONTROL_INVENTORY_UP",
    "CONTROL_INVENTORY_DOWN",
    "CONTROL_INVENTORY_LEFT",
    "CONTROL_INVENTORY_RIGHT",
    "CONTROL_FOCUS_UP",
    "CONTROL_FOCUS_DOWN",
    "CONTROL_FOCUS_LEFT",
    "CONTROL_FOCUS_RIGHT",
    "CONTROL_MENU_UP",
    "CONTROL_MENU_DOWN",
    "CONTROL_MENU_LEFT",
    "CONTROL_MENU_RIGHT",
    "CONTROL_MOVE_UP",
    "CONTROL_MOVE_DOWN",
    "CONTROL_MOVE_LEFT",
    "CONTROL_MOVE_RIGHT",
    "CONTROL_ROTATE_LEFT",
    "CONTROL_ROTATE_RIGHT",
    "CONTROL_PAGE_LEFT",
    "CONTROL_PAGE_RIGHT",
    "CONTROL_PRESET_LEFT",
    "CONTROL_PRESET_RIGHT",
    "CONTROL_PRESET_DPAD_UP",
    "CONTROL_PRESET_DPAD_DOWN",
    "CONTROL_PRESET_DPAD_LEFT",
    "CONTROL_PRESET_DPAD_RIGHT",
    "CONTROL_PRESET_RSTICK_UP",
    "CONTROL_PRESET_RSTICK_DOWN",
    "CONTROL_PRESET_RSTICK_LEFT",
    "CONTROL_PRESET_RSTICK_RIGHT",
    "CONTROL_NEXTVALUE",
    "CONTROL_PREVVALUE",
    "CONTROL_INSPECT",
    "CONTROL_PUTSTACK",
    "CONTROL_SKIN_PRESETS",
    "CONTROL_ACTION",
    "CONTROL_ATTACK",
    "CONTROL_PRIMARY",
    "CONTROL_SECONDARY",
    "CONTROL_CAM_AND_INV_MODIFIER",
    "CONTROL_AXISALIGNEDPLACEMENT_TOGGLEMOD",
    "CONTROL_AXISALIGNEDPLACEMENT_CYCLEGRID",
    "CONTROL_SCROLLBACK",
    "CONTROL_SCROLLFWD",
    "CONTROL_OPEN_CRAFTING",
    "CONTROL_OPEN_INVENTORY",
    "CONTROL_MENU_L2",
    "CONTROL_MENU_R2",
    "CONTROL_MAP_ZOOM_IN",
    "CONTROL_MAP_ZOOM_OUT",
    "CONTROL_TARGET_LOCK",
    "CONTROL_OPEN_COMMAND_WHEEL",
    "CONTROL_TOGGLE_PLAYER_STATUS",

    -- Controller mod 常见映射变量
    "CHANGE_CONTROL_LEFT",
    "CHANGE_CONTROL_RIGHT",
    "CHANGE_CONTROL_LB",
    "CHANGE_CONTROL_RB",
    "CHANGE_CONTROL_LT",
    "CHANGE_CONTROL_RT",
}

local function ControllerButtonDebugAddName(map, value, name)
    if type(value) ~= "number" or name == nil then
        return
    end
    map[value] = map[value] or {}
    for _, old_name in ipairs(map[value]) do
        if old_name == name then
            return
        end
    end
    table.insert(map[value], name)
end

local function InitControllerButtonDebugMaps()
    if controller_button_debug_value_to_dst_names ~= nil and controller_button_debug_value_to_mod_names ~= nil then
        return
    end

    controller_button_debug_value_to_dst_names = {}
    controller_button_debug_value_to_mod_names = {}

    -- 先扫描 GLOBAL 中已存在的 CONTROL_ / CHANGE_CONTROL_ 名称。
    for name, value in pairs(G) do
        if type(name) == "string" then
            if string.sub(name, 1, 8) == "CONTROL_" then
                ControllerButtonDebugAddName(controller_button_debug_value_to_dst_names, value, name)
            elseif string.sub(name, 1, 15) == "CHANGE_CONTROL_" then
                ControllerButtonDebugAddName(controller_button_debug_value_to_mod_names, value, name)
            end
        end
    end

    -- 再补一组常见名称，避免某些变量后加载或未被 pairs 扫到。
    for _, name in ipairs(CONTROLLER_BUTTON_DEBUG_FALLBACK_NAMES) do
        local value = SafeRawGet(G, name)
        if value ~= nil then
            if string.sub(name, 1, 8) == "CONTROL_" then
                ControllerButtonDebugAddName(controller_button_debug_value_to_dst_names, value, name)
            elseif string.sub(name, 1, 15) == "CHANGE_CONTROL_" then
                ControllerButtonDebugAddName(controller_button_debug_value_to_mod_names, value, name)
            end
        end
    end
end

local function JoinControllerButtonDebugNames(list)
    if list == nil or #list <= 0 then
        return "无"
    end
    table.sort(list)
    return table.concat(list, ", ")
end

local function GetControllerButtonDebugNamesForValue(value, mod_only)
    InitControllerButtonDebugMaps()
    if type(value) ~= "number" then
        return nil
    end
    if mod_only then
        return controller_button_debug_value_to_mod_names[value]
    end
    return controller_button_debug_value_to_dst_names[value]
end

local function IsControllerButtonDebugControlPressed(value)
    if value == nil then
        return false
    end
    if G.TheInput ~= nil and G.TheInput.IsControlPressed ~= nil then
        local ok, pressed = SafePCall(function()
            return G.TheInput:IsControlPressed(value)
        end)
        if ok and pressed == true then
            return true
        end
    end
    if G.TheSim ~= nil and G.TheSim.GetDigitalControl ~= nil then
        local ok, pressed = SafePCall(function()
            return G.TheSim:GetDigitalControl(value)
        end)
        if ok and pressed == true then
            return true
        end
    end
    return false
end

local function SayControllerButtonDebug(inst, raw_control, dst_names, mod_names, source)
    if not IsControllerButtonDebugEnabled() then
        return
    end
    inst = inst or (G.ThePlayer ~= nil and G.ThePlayer or nil)
    if inst == nil then
        return
    end

    local now = G.GetTime ~= nil and G.GetTime() or 0
    local signature = tostring(source or "") .. "|" .. tostring(raw_control or "") .. "|" .. JoinControllerButtonDebugNames(dst_names) .. "|" .. JoinControllerButtonDebugNames(mod_names)
    if signature == controller_button_debug_last_signature and now - controller_button_debug_last_time < 0.35 then
        return
    end
    controller_button_debug_last_signature = signature
    controller_button_debug_last_time = now

    local text = "按键调试\nRAW: " .. tostring(raw_control or "轮询")
        .. "\nDST: " .. JoinControllerButtonDebugNames(dst_names)
        .. "\nMOD: " .. JoinControllerButtonDebugNames(mod_names)
    SayByPlayer(inst, text)
end

local function DebugControllerButtonFromOnControl(inst, control, down)
    if not IsControllerButtonDebugEnabled() or not down then
        return
    end
    InitControllerButtonDebugMaps()
    local dst_names = GetControllerButtonDebugNamesForValue(control, false)
    local mod_names = GetControllerButtonDebugNamesForValue(control, true)
    SayControllerButtonDebug(inst, control, dst_names, mod_names, "oncontrol")
end

local function CollectPressedControllerButtonDebugNames()
    InitControllerButtonDebugMaps()
    local dst_names = {}
    local mod_names = {}

    for value, names in pairs(controller_button_debug_value_to_dst_names or {}) do
        if IsControllerButtonDebugControlPressed(value) then
            for _, name in ipairs(names) do
                table.insert(dst_names, name)
            end
        end
    end

    for value, names in pairs(controller_button_debug_value_to_mod_names or {}) do
        if IsControllerButtonDebugControlPressed(value) then
            for _, name in ipairs(names) do
                table.insert(mod_names, name)
            end
        end
    end

    return dst_names, mod_names
end

local function StartControllerButtonDebug(inst)
    if not IsControllerButtonDebugEnabled() or inst == nil or controller_button_debug_started then
        return
    end
    controller_button_debug_started = true

    inst:DoTaskInTime(1, function()
        SayByPlayer(inst, Text("debug_enabled"))
    end)

    if inst.DoPeriodicTask ~= nil then
        inst._aq_controller_button_debug_task = inst._aq_controller_button_debug_task or inst:DoPeriodicTask(CONTROLLER_BUTTON_DEBUG_POLL_INTERVAL, function()
            local dst_names, mod_names = CollectPressedControllerButtonDebugNames()
            if (dst_names ~= nil and #dst_names > 0) or (mod_names ~= nil and #mod_names > 0) then
                SayControllerButtonDebug(inst, nil, dst_names, mod_names, "poll")
            end
        end)
    end
end


return
{
    Start = StartControllerButtonDebug,
    DebugFromOnControl = DebugControllerButtonFromOnControl,
}
end

return MakeControllerButtonDebug
