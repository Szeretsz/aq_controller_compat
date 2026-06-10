local function MakeControllerAnnounce(deps)
local G = deps.G
local ENABLE_ANNOUNCE = deps.ENABLE_ANNOUNCE
local ANNOUNCE_SKIP_TAGS = deps.ANNOUNCE_SKIP_TAGS
local SafeRawGet = deps.SafeRawGet
local SafePCall = deps.SafePCall
local SayByPlayer = deps.SayByPlayer
local SayControllerTip = deps.SayControllerTip
local Text = deps.Text
local IsControllerInspectControl = deps.IsControllerInspectControl
local IsControllerCraftingMenuOpen = deps.IsControllerCraftingMenuOpen
local GetControllerFacingVectors = deps.GetControllerFacingVectors

local CONTROLLER_ANNOUNCE_COOLDOWN = 0.5
local CONTROLLER_ANNOUNCE_DOUBLE_TAP_TIME = 0.45
local CONTROLLER_ANNOUNCE_RANGE = 15

local controller_announce_last_time = 0
local controller_announce_last_tap_time = 0
local controller_announce_last_tap_prefab = nil
local controller_dpad_up_last_time = 0

local function IsValidAnnounceEntity(ent)
    return ent ~= nil
        and ent.Transform ~= nil
        and ent.IsValid ~= nil
        and ent:IsValid()
        and not ent:HasTag("INLIMBO")
        and not ent:HasTag("NOCLICK")
end

local function TryCallNoArgMethod(obj, method_name)
    if obj == nil or method_name == nil then
        return nil
    end

    local fn = obj[method_name]
    if type(fn) ~= "function" then
        return nil
    end

    local ok, result = SafePCall(function()
        return fn(obj)
    end)

    if ok then
        return result
    end

    return nil
end

local function IsBlankString(str)
    return type(str) ~= "string" or str:gsub("%s", "") == ""
end

local function GetEntityDisplayName(ent)
    if ent == nil then
        return "未知目标"
    end

    local name = nil

    if ent.GetBasicDisplayName ~= nil then
        local ok, result = SafePCall(function()
            return ent:GetBasicDisplayName()
        end)
        if ok then
            name = result
        end
    end

    if IsBlankString(name) then
        name = ent.name
    end

    if IsBlankString(name) and ent.prefab ~= nil and G.STRINGS ~= nil and G.STRINGS.NAMES ~= nil then
        local stringlib = SafeRawGet(G, "string") or string
        local key = stringlib.upper(tostring(ent.prefab))
        name = G.STRINGS.NAMES[key]
    end

    if IsBlankString(name) then
        name = ent.prefab or "未知目标"
    end

    return tostring(name)
end

local function GetEntityStackText(ent)
    local stackable = ent ~= nil and ent.replica ~= nil and ent.replica.stackable or nil
    if stackable ~= nil and stackable.StackSize ~= nil then
        local ok, size = SafePCall(function()
            return stackable:StackSize()
        end)
        if ok and size ~= nil and size > 1 then
            return " ×" .. tostring(size)
        end
    end

    return ""
end

local function FormatControllerDistance(inst, ent)
    local mathlib = SafeRawGet(G, "math") or math
    local stringlib = SafeRawGet(G, "string") or string

    if inst == nil or ent == nil or inst.GetPosition == nil or ent.GetPosition == nil then
        return "?"
    end

    local a = inst:GetPosition()
    local b = ent:GetPosition()
    local dx = (a.x or 0) - (b.x or 0)
    local dz = (a.z or 0) - (b.z or 0)
    return stringlib.format("%.1f", mathlib.sqrt(dx * dx + dz * dz))
end

local function GetHealthMethodNumber(obj, method_name)
    if obj == nil or type(obj[method_name]) ~= "function" then
        return nil
    end

    local ok, result = SafePCall(function()
        return obj[method_name](obj)
    end)
    return ok and type(result) == "number" and result or nil
end

local function GetPrefabTuningHealth(ent)
    if ent == nil or ent.prefab == nil or G.TUNING == nil then
        return nil
    end

    local stringlib = SafeRawGet(G, "string") or string
    local key = stringlib.upper(tostring(ent.prefab)) .. "_HEALTH"
    local value = G.TUNING[key]
    return type(value) == "number" and value or nil
end

local function GetEntityHealthText(ent)
    local cur = nil
    local max = nil
    local percent = nil

    local component_health = ent ~= nil and ent.components ~= nil and ent.components.health or nil
    if component_health ~= nil then
        cur = type(component_health.currenthealth) == "number" and component_health.currenthealth
            or GetHealthMethodNumber(component_health, "GetCurrent")
        max = GetHealthMethodNumber(component_health, "GetMaxWithPenalty")
            or GetHealthMethodNumber(component_health, "Max")
            or GetHealthMethodNumber(component_health, "GetMaxHealth")
            or (type(component_health.maxhealth) == "number" and component_health.maxhealth or nil)
        percent = GetHealthMethodNumber(component_health, "GetPercent")
    end

    local replica_health = ent ~= nil and ent.replica ~= nil and ent.replica.health or nil
    if (cur == nil or max == nil) and replica_health ~= nil then
        cur = cur or GetHealthMethodNumber(replica_health, "GetCurrent")
        max = max
            or GetHealthMethodNumber(replica_health, "MaxWithPenalty")
            or GetHealthMethodNumber(replica_health, "Max")
            or GetHealthMethodNumber(replica_health, "GetMaxHealth")
        percent = percent or GetHealthMethodNumber(replica_health, "GetPercent")
    end

    local tuning_max = GetPrefabTuningHealth(ent)
    if tuning_max ~= nil and tuning_max > 0 and (max == nil or max <= 100 and tuning_max > max) then
        percent = percent or (cur ~= nil and max ~= nil and max > 0 and cur / max or nil)
        max = tuning_max
        if percent ~= nil then
            cur = max * percent
        elseif cur == nil then
            cur = max
        end
    end

    if cur ~= nil and max ~= nil and max > 0 then
        local mathlib = SafeRawGet(G, "math") or math
        return "，HP " .. tostring(mathlib.floor(cur + 0.5)) .. "/" .. tostring(mathlib.floor(max + 0.5))
    end

    return ""
end

local function CountNearbySamePrefab(target)
    if target == nil or target.prefab == nil or target.GetPosition == nil or G.TheSim == nil then
        return 1
    end

    local pos = target:GetPosition()
    local count = 0

    for _, ent in pairs(G.TheSim:FindEntities(pos.x, 0, pos.z, CONTROLLER_ANNOUNCE_RANGE, nil, ANNOUNCE_SKIP_TAGS)) do
        if IsValidAnnounceEntity(ent) and ent.prefab == target.prefab then
            count = count + 1
        end
    end

    if count < 1 then
        return 1
    end

    return count
end

local function BuildControllerAnnouncement(inst, target)
    local name = GetEntityDisplayName(target)
    local stack_text = GetEntityStackText(target)
    local distance = FormatControllerDistance(inst, target)
    local hp_text = GetEntityHealthText(target)
    local count = CountNearbySamePrefab(target)

    if count > 1 then
        return "附近有 " .. tostring(count) .. " 个 " .. name .. stack_text .. "，距离 " .. distance .. hp_text
    end

    return name .. stack_text .. "，距离 " .. distance .. hp_text
end

local function SayControllerAnnouncement(inst, message)
    if message == nil then
        return false
    end

    local now = G.GetTime ~= nil and G.GetTime() or 0
    if now - controller_announce_last_time < CONTROLLER_ANNOUNCE_COOLDOWN then
        return true
    end
    controller_announce_last_time = now

    local prefix = G.STRINGS ~= nil and G.STRINGS.LMB or ""
    local text = prefix ~= "" and (prefix .. " " .. message) or message

    if G.TheNet ~= nil and G.TheNet.Say ~= nil then
        -- 第二个参数传 false，避免组合修饰键影响聊天频道。
        G.TheNet:Say(text, false)
        return true
    end

    SayByPlayer(inst, message)
    return true
end

local function GetControllerInspectAnnounceTarget(pc)
    if pc == nil then
        return nil
    end

    local target = TryCallNoArgMethod(pc, "GetControllerInspectTarget")
        or TryCallNoArgMethod(pc, "GetInspectTarget")
        or pc.controller_inspect_target

    if IsValidAnnounceEntity(target) then
        return target
    end

    target = TryCallNoArgMethod(pc, "GetControllerTarget")
        or pc.controller_target
        or TryCallNoArgMethod(pc, "GetControllerAltTarget")
        or pc.controller_alt_target

    if IsValidAnnounceEntity(target) then
        return target
    end

    if G.TheInput ~= nil and G.TheInput.GetWorldEntityUnderMouse ~= nil then
        target = G.TheInput:GetWorldEntityUnderMouse()
        if IsValidAnnounceEntity(target) then
            return target
        end
    end

    if G.ConsoleWorldEntityUnderMouse ~= nil then
        target = G.ConsoleWorldEntityUnderMouse()
        if IsValidAnnounceEntity(target) then
            return target
        end
    end

    return nil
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

local function IsWidgetDescendantOf(widget, root)
    if widget == nil or root == nil then
        return false
    end

    local cur = widget
    local depth = 0
    while cur ~= nil and depth < 16 do
        if cur == root then
            return true
        end
        cur = cur.parent
        depth = depth + 1
    end

    return false
end

local function IsControllerCraftingMenuFocused(pc)
    if IsControllerCraftingMenuOpen == nil or not IsControllerCraftingMenuOpen(pc) then
        return false
    end

    local inst = pc ~= nil and pc.inst or nil
    local hud = inst ~= nil and inst.HUD or nil
    local controls = hud ~= nil and hud.controls or nil
    local craftingmenu = controls ~= nil and controls.craftingmenu or nil
    return IsWidgetDescendantOf(GetFocusedWidget(), craftingmenu)
end

local function FindNearbyControllerAnnounceTarget(pc)
    if pc == nil or pc.inst == nil or pc.inst.GetPosition == nil or G.TheSim == nil then
        return nil
    end

    local inst = pc.inst
    local pos = inst:GetPosition()
    local forward = GetControllerFacingVectors(inst)
    local mathlib = SafeRawGet(G, "math") or math
    local best_ent = nil
    local best_score = nil

    for _, ent in pairs(G.TheSim:FindEntities(pos.x, 0, pos.z, CONTROLLER_ANNOUNCE_RANGE, nil, ANNOUNCE_SKIP_TAGS)) do
        if ent ~= inst and IsValidAnnounceEntity(ent) then
            local name = GetEntityDisplayName(ent)
            if not IsBlankString(name) then
                local ent_pos = ent:GetPosition()
                local dx = ent_pos.x - pos.x
                local dz = ent_pos.z - pos.z
                local distsq = dx * dx + dz * dz
                local score = distsq

                if forward ~= nil and distsq > 0.0001 then
                    local dot = (dx * forward.x + dz * forward.z) / mathlib.sqrt(distsq)
                    if dot < -0.2 then
                        score = score + 1000
                    else
                        score = score - dot * 2
                    end
                end

                if best_score == nil or score < best_score then
                    best_score = score
                    best_ent = ent
                end
            end
        end
    end

    return best_ent
end

local function TryControllerInspectAnnouncement(pc, control, down, explicit_target)
    if not ENABLE_ANNOUNCE then
        return false
    end

    if not down or pc == nil or pc.inst == nil then
        return false
    end

    if IsControllerCraftingMenuFocused(pc) then
        return false
    end

    -- 只接受 OnControl 传入的真实检查控制；不接受 DoControllerInspectButton 的 nil control 兜底。
    -- 这样双击上方向键仍交给手柄 mod 自己处理物品栏宣告，不会回退到环境目标。
    if control == nil or not IsControllerInspectControl(control) then
        return false
    end

    -- 如果刚刚按过十字上，说明这次输入属于手柄 mod 的物品栏宣告流程，
    -- 不能回退到环境目标，否则会把“双击上宣告物品栏物品”误变成环境宣告。
    local now = G.GetTime ~= nil and G.GetTime() or 0
    if controller_dpad_up_last_time ~= 0 and now - controller_dpad_up_last_time <= 0.35 then
        return false
    end

    -- 不再使用肩键+检查键。单击检查键仍交给原版检查；只有双击检查键才宣告环境目标。
    -- 建筑放置和 AOE 技能瞄准时不接管检查键，避免影响原有操作。
    if pc.placer_recipe ~= nil then
        return false
    end

    if pc.IsAOETargeting ~= nil and pc:IsAOETargeting() then
        return false
    end

    local target = explicit_target
    if not IsValidAnnounceEntity(target) then
        target = GetControllerInspectAnnounceTarget(pc)
    end
    if not IsValidAnnounceEntity(target) then
        target = FindNearbyControllerAnnounceTarget(pc)
    end

    local prefab = target ~= nil and target.prefab or "__none__"
    local is_double_tap = controller_announce_last_tap_prefab == prefab
        and now - controller_announce_last_tap_time <= CONTROLLER_ANNOUNCE_DOUBLE_TAP_TIME

    controller_announce_last_tap_time = now
    controller_announce_last_tap_prefab = prefab

    if not is_double_tap then
        return false
    end

    controller_announce_last_tap_time = 0
    controller_announce_last_tap_prefab = nil

    if not IsValidAnnounceEntity(target) then
        SayByPlayer(pc.inst, Text("announce_no_target"))
        return true
    end

    SayControllerTip(pc.inst, "announce_start", Text("announce_start"), 0.5)
    return SayControllerAnnouncement(pc.inst, BuildControllerAnnouncement(pc.inst, target))
end


return
{
    NoteDPadUp = function()
        controller_dpad_up_last_time = G.GetTime ~= nil and G.GetTime() or 0
    end,
    TryInspect = TryControllerInspectAnnouncement,
}
end

return MakeControllerAnnounce
