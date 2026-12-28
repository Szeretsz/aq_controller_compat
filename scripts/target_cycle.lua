local function MakeControllerTargetCycle(deps)
local G = deps.G
local SafeRawGet = deps.SafeRawGet
local SafePCall = deps.SafePCall
local IsValidEntity = deps.IsValidEntity
local IsActualRightShoulderPressed = deps.IsActualRightShoulderPressed
local IsControllerCraftingMenuOpen = deps.IsControllerCraftingMenuOpen
local IsControllerActive = deps.IsControllerActive

local CYCLE_RADIUS = 6
local CYCLE_CLUSTER_RADIUS = 1.5
local CYCLE_HOLD_TIME = 3.0
local CYCLE_RESUME_DISTANCE_SQ = 4
local CYCLE_STICK_PRESS_THRESHOLD = 0.24
local CYCLE_STICK_RELEASE_THRESHOLD = 0.12
local DEBUG_BLOCK_REPEAT_TIME = 0.75
local TARGET_EXCLUDE_TAGS = {"DECOR", "FX", "INLIMBO", "NOCLICK", "player"}
local DEGREES = G.DEGREES or math.pi / 180
local DEBUG_CYCLE = false

local function GetNow()
    return G.GetTime ~= nil and G.GetTime() or 0
end

local function GetGlobal(name)
    return SafeRawGet ~= nil and SafeRawGet(G, name) or G[name]
end

local function IsMoveLeftControl(control)
    return control ~= nil and control == GetGlobal("CONTROL_MOVE_LEFT")
end

local function IsMoveRightControl(control)
    return control ~= nil and control == GetGlobal("CONTROL_MOVE_RIGHT")
end

local function IsCycleControl(control)
    return IsMoveLeftControl(control) or IsMoveRightControl(control)
end

local function GetAnalogControlValue(control)
    if control == nil or G.TheInput == nil or G.TheInput.GetAnalogControlValue == nil then
        return 0
    end
    return G.TheInput:GetAnalogControlValue(control) or 0
end

local function GetStickCycleX()
    local left = GetAnalogControlValue(GetGlobal("CONTROL_MOVE_LEFT"))
    local right = GetAnalogControlValue(GetGlobal("CONTROL_MOVE_RIGHT"))
    return right - left
end

local function GetStickCycleDir()
    local xdir = GetStickCycleX()
    if xdir >= CYCLE_STICK_PRESS_THRESHOLD then
        return 1
    elseif xdir <= -CYCLE_STICK_PRESS_THRESHOLD then
        return -1
    end
    return nil
end

local function IsStickCycleReleased()
    local xdir = GetStickCycleX()
    return xdir < CYCLE_STICK_RELEASE_THRESHOLD and xdir > -CYCLE_STICK_RELEASE_THRESHOLD
end

local function IsControllerUsableForCycle()
    if IsControllerActive ~= nil and IsControllerActive() then
        return true
    end

    if G.TheInput ~= nil and G.TheInput.ControllerAttached ~= nil then
        local ok, attached
        if SafePCall ~= nil then
            ok, attached = SafePCall(function()
                return G.TheInput:ControllerAttached()
            end)
        else
            ok, attached = true, G.TheInput:ControllerAttached()
        end
        if ok and attached == true then
            return true
        end
    end

    return IsControllerActive == nil
end

local function IsEntityVisible(ent)
    return ent ~= nil
        and ent.entity ~= nil
        and ent.entity.IsVisible ~= nil
        and ent.entity:IsVisible()
end

local function IsCandidateBaseValid(inst, ent)
    return ent ~= nil
        and ent ~= inst
        and (IsValidEntity == nil or IsValidEntity(ent))
        and IsEntityVisible(ent)
        and ent.Transform ~= nil
end

local function SafeMethod(obj, method_name, ...)
    local fn = obj ~= nil and obj[method_name] or nil
    if type(fn) ~= "function" then
        return false, nil
    end

    if SafePCall ~= nil then
        return SafePCall(function(...)
            return fn(obj, ...)
        end, ...)
    end

    return true, fn(obj, ...)
end

local function GetSceneControllerAction(pc, ent)
    local ok, lmb, rmb = SafeMethod(pc, "GetSceneItemControllerAction", ent)
    return ok and lmb or nil, ok and rmb or nil
end

local function HasSceneControllerAction(pc, ent)
    local lmb, rmb = GetSceneControllerAction(pc, ent)
    return lmb ~= nil or rmb ~= nil
end

local function GetInventoryUseAction(pc, ent)
    local ok_cursor, inv_obj = SafeMethod(pc, "GetCursorInventoryObject")
    if not ok_cursor or inv_obj == nil then
        return nil
    end

    local ok_action, action = SafeMethod(pc, "GetItemUseAction", inv_obj, ent)
    if ok_action and action ~= nil and (action.target == nil or action.target == ent) then
        return action
    end
    return nil
end

local function HasInventoryUseAction(pc, ent)
    return GetInventoryUseAction(pc, ent) ~= nil
end

local function GetActionPickerMouseActions(pc, ent)
    local inst = pc ~= nil and pc.inst or nil
    local picker = inst ~= nil
        and inst.components ~= nil
        and inst.components.playeractionpicker
        or nil

    if picker == nil or picker.DoGetMouseActions == nil or ent == nil or ent.GetPosition == nil then
        return nil, nil
    end

    local ok, lmb, rmb
    if SafePCall ~= nil then
        ok, lmb, rmb = SafePCall(function()
            return picker:DoGetMouseActions(ent:GetPosition(), ent)
        end)
    else
        ok, lmb, rmb = true, picker:DoGetMouseActions(ent:GetPosition(), ent)
    end

    return ok and lmb or nil, ok and rmb or nil
end

local function HasActionPickerMouseAction(pc, ent)
    local lmb, rmb = GetActionPickerMouseActions(pc, ent)
    return lmb ~= nil or rmb ~= nil
end

local function GetTargetAction(pc, ent)
    local lmb = GetSceneControllerAction(pc, ent)
    if lmb ~= nil then
        return lmb
    end

    local inv_action = GetInventoryUseAction(pc, ent)
    if inv_action ~= nil then
        return inv_action
    end

    local mouse_lmb, mouse_rmb = GetActionPickerMouseActions(pc, ent)
    return mouse_lmb or mouse_rmb
end

local function CanInspect(inst, ent)
    if ent == nil or not ent:HasTag("inspectable") then
        return false
    end

    if inst ~= nil and inst.CanExamine ~= nil then
        local ok, result
        if SafePCall ~= nil then
            ok, result = SafePCall(function() return inst:CanExamine() end)
        else
            ok, result = true, inst:CanExamine()
        end
        if ok and result == false then
            return false
        end
    end

    return true
end

local function IsCandidateTarget(pc, ent)
    local inst = pc ~= nil and pc.inst or nil
    if not IsCandidateBaseValid(inst, ent) then
        return false
    end

    return CanInspect(inst, ent)
        or HasSceneControllerAction(pc, ent)
        or HasInventoryUseAction(pc, ent)
        or HasActionPickerMouseAction(pc, ent)
end

local function GetFacing(inst)
    if inst == nil or inst.Transform == nil then
        return 0, 0
    end

    local heading_angle = -inst.Transform:GetRotation()
    return math.cos(heading_angle * DEGREES), math.sin(heading_angle * DEGREES)
end

local function GetEntityGuid(ent)
    return ent ~= nil and (ent.GUID or ent.guid or 0) or 0
end

local function ScoreTarget(inst, ent, dirx, dirz)
    local x, _, z = inst.Transform:GetWorldPosition()
    local x1, _, z1 = ent.Transform:GetWorldPosition()
    local dx, dz = x1 - x, z1 - z
    local dsq = dx * dx + dz * dz
    local dist = dsq > 0 and math.sqrt(dsq) or 0
    local dot = dist > 0 and (dx / dist * dirx + dz / dist * dirz) or 1
    local angle_component = (dot + 1) / 2
    local close_bonus = dsq < 1 and 1 or 0

    return angle_component + close_bonus - dsq * 0.025
end

local function SortTargets(inst, targets)
    local dirx, dirz = GetFacing(inst)
    table.sort(targets, function(a, b)
        local ascore = ScoreTarget(inst, a, dirx, dirz)
        local bscore = ScoreTarget(inst, b, dirx, dirz)
        if ascore ~= bscore then
            return ascore > bscore
        end

        local aguid = GetEntityGuid(a)
        local bguid = GetEntityGuid(b)
        if aguid ~= bguid then
            return aguid < bguid
        end

        return tostring(a) < tostring(b)
    end)
end

local function GetCurrentControllerTarget(pc)
    return pc ~= nil
        and pc.GetControllerTarget ~= nil
        and pc:GetControllerTarget()
        or pc ~= nil and pc.controller_target
        or nil
end

local function GetAltControllerTarget(pc)
    if pc == nil then
        return nil
    end

    local ok, target = SafeMethod(pc, "GetControllerAltTarget")
    if ok and target ~= nil then
        return target
    end
    return pc.controller_alt_target
end

local function GetAttackControllerTarget(pc)
    if pc == nil then
        return nil
    end

    local ok, target = SafeMethod(pc, "GetControllerAttackTarget")
    if ok and target ~= nil then
        return target
    end
    return pc.controller_attack_target
end

local function AddCandidate(pc, targets, seen, ent)
    ent = ent ~= nil and (ent.client_forward_target or ent) or nil
    if ent ~= nil and not seen[ent] and IsCandidateTarget(pc, ent) then
        table.insert(targets, ent)
        seen[ent] = true
        return true
    end
    return false
end

local function AddClusterAround(pc, targets, seen, center, radius)
    if center == nil or center.Transform == nil or G.TheSim == nil then
        return
    end

    AddCandidate(pc, targets, seen, center)

    local x, y, z = center.Transform:GetWorldPosition()
    local ents = G.TheSim:FindEntities(x, y, z, radius, nil, TARGET_EXCLUDE_TAGS)
    for _, ent in ipairs(ents) do
        AddCandidate(pc, targets, seen, ent)
    end
end

local function AddPlayerFallbackTargets(pc, targets, seen)
    local inst = pc ~= nil and pc.inst or nil
    if inst == nil or inst.Transform == nil or G.TheSim == nil then
        return
    end

    local x, y, z = inst.Transform:GetWorldPosition()
    local ents = G.TheSim:FindEntities(x, y, z, CYCLE_RADIUS, nil, TARGET_EXCLUDE_TAGS)
    for _, ent in ipairs(ents) do
        AddCandidate(pc, targets, seen, ent)
    end
end

local function BuildTargets(pc)
    local inst = pc ~= nil and pc.inst or nil
    if inst == nil or inst.Transform == nil or G.TheSim == nil then
        return {}
    end

    local targets = {}
    local seen = {}

    local current = GetCurrentControllerTarget(pc)
    local alt = GetAltControllerTarget(pc)
    local attack = GetAttackControllerTarget(pc)

    AddClusterAround(pc, targets, seen, current, CYCLE_CLUSTER_RADIUS)
    AddClusterAround(pc, targets, seen, alt, CYCLE_CLUSTER_RADIUS)
    AddClusterAround(pc, targets, seen, attack, CYCLE_CLUSTER_RADIUS)

    if #targets <= 1 then
        AddPlayerFallbackTargets(pc, targets, seen)
    end

    SortTargets(inst, targets)
    return targets
end

local function DescribeTarget(ent)
    if ent == nil then
        return "nil"
    end

    local prefab = ent.prefab or ent.name or tostring(ent)
    local guid = ent.GUID or ent.guid or "?"
    return tostring(prefab) .. "#" .. tostring(guid)
end

local function DebugTargets(reason, dir, targets, selected_index)
    if not DEBUG_CYCLE then
        return
    end

    local selected = selected_index ~= nil and targets[selected_index] or nil
    print(string.format(
        "[AQ target_cycle] %s dir=%s count=%d selected=%s index=%s",
        tostring(reason),
        tostring(dir),
        targets ~= nil and #targets or 0,
        DescribeTarget(selected),
        tostring(selected_index)
    ))

    if targets ~= nil then
        local max = math.min(#targets, 8)
        for i = 1, max do
            print(string.format("[AQ target_cycle] candidate[%d]=%s", i, DescribeTarget(targets[i])))
        end
    end
end

local function DebugBlock(pc, reason)
    if not DEBUG_CYCLE or pc == nil then
        return
    end

    local now = GetNow()
    if pc._aq_target_cycle_last_block_reason == reason
        and pc._aq_target_cycle_last_block_time ~= nil
        and now - pc._aq_target_cycle_last_block_time < DEBUG_BLOCK_REPEAT_TIME then

        return
    end

    pc._aq_target_cycle_last_block_reason = reason
    pc._aq_target_cycle_last_block_time = now
    print("[AQ target_cycle] blocked reason=" .. tostring(reason))
end

local function FindTargetIndex(targets, target)
    if target == nil then
        return nil
    end

    for i, ent in ipairs(targets) do
        if ent == target then
            return i
        end
    end
end

local function Clear(pc)
    if pc == nil then
        return
    end

    pc._aq_target_cycle_targets = nil
    pc._aq_target_cycle_target = nil
    pc._aq_target_cycle_index = nil
    pc._aq_target_cycle_hold_until = nil
    pc._aq_target_cycle_anchor_x = nil
    pc._aq_target_cycle_anchor_z = nil
    pc._aq_target_cycle_stick_dir = nil
end

local function GetHudCycleBlockReason(pc)
    local inst = pc ~= nil and pc.inst or nil
    local hud = inst ~= nil and inst.HUD or nil
    if hud == nil then
        return nil
    end

    if hud.IsSpellWheelOpen ~= nil then
        local ok, result = SafePCall(function()
            return hud:IsSpellWheelOpen()
        end)
        if ok and result == true then
            return "spellwheel"
        end
    end

    return nil
end

local function IsHudBlockingCycle(pc)
    return GetHudCycleBlockReason(pc) ~= nil
end

local function CanCycle(pc)
    if pc == nil or pc.inst == nil then
        DebugBlock(pc, "no_playercontroller")
        return false
    end

    if not IsControllerUsableForCycle() then
        DebugBlock(pc, "controller_inactive")
        return false
    end

    if IsActualRightShoulderPressed == nil or not IsActualRightShoulderPressed() then
        DebugBlock(pc, "rb_not_pressed")
        return false
    end

    local hud_block_reason = GetHudCycleBlockReason(pc)
    if hud_block_reason ~= nil then
        DebugBlock(pc, "hud_" .. hud_block_reason)
        return false
    end

    if pc.IsAOETargeting ~= nil then
        local ok, result = SafePCall(function()
            return pc:IsAOETargeting()
        end)
        if ok and result == true then
            DebugBlock(pc, "aoe_targeting")
            return false
        end
    end

    if pc.placer ~= nil or (pc.deployplacer ~= nil and pc.deploy_mode) then
        DebugBlock(pc, "placer_active")
        return false
    end

    return true
end

local function IsCycleStateBlocked(pc)
    if pc == nil then
        return true
    end

    if IsHudBlockingCycle(pc) then
        return true
    end

    if pc.IsAOETargeting ~= nil then
        local ok, result = SafePCall(function()
            return pc:IsAOETargeting()
        end)
        if ok and result == true then
            return true
        end
    end

    return pc.placer ~= nil or (pc.deployplacer ~= nil and pc.deploy_mode)
end

local function GetNextIndex(current_index, count, dir)
    if count <= 0 then
        return nil
    end

    local index = current_index or 1
    index = index + dir
    if index < 1 then
        return count
    elseif index > count then
        return 1
    end
    return index
end

local function SelectTarget(pc, targets, index)
    local target = targets[index]
    if target == nil then
        Clear(pc)
        return false
    end

    local x, _, z = pc.inst.Transform:GetWorldPosition()
    pc._aq_target_cycle_targets = targets
    pc._aq_target_cycle_target = target
    pc._aq_target_cycle_index = index
    pc._aq_target_cycle_hold_until = GetNow() + CYCLE_HOLD_TIME
    pc._aq_target_cycle_anchor_x = x
    pc._aq_target_cycle_anchor_z = z

    pc.controller_target = target
    pc.controller_target_action = GetTargetAction(pc, target)
    pc.controller_target_age = 0
    return true
end

local function TryControl(pc, control, down)
    if not IsCycleControl(control) then
        return false
    end

    local rb_pressed = IsActualRightShoulderPressed ~= nil and IsActualRightShoulderPressed()
    if rb_pressed then
        if down and not CanCycle(pc) then
            Clear(pc)
            return false
        end
        return true
    end

    return not down and pc ~= nil and pc._aq_target_cycle_target ~= nil
end

local function IsCycleComboHeld(pc)
    return pc ~= nil
        and IsActualRightShoulderPressed ~= nil
        and IsActualRightShoulderPressed()
        and GetStickCycleDir() ~= nil
end

local function TryCycleDir(pc, dir)
    if not CanCycle(pc) then
        Clear(pc)
        return false
    end

    local targets = BuildTargets(pc)
    if #targets <= 1 then
        if #targets == 1 then
            DebugTargets("stick-single", dir, targets, 1)
            SelectTarget(pc, targets, 1)
        else
            DebugTargets("stick-empty", dir, targets, nil)
            Clear(pc)
        end
        return true
    end

    local current = pc._aq_target_cycle_target
    if current == nil or not IsCandidateTarget(pc, current) then
        current = GetCurrentControllerTarget(pc)
    end

    local current_index = FindTargetIndex(targets, current)
    local index = GetNextIndex(current_index, #targets, dir)
    DebugTargets("stick", dir, targets, index)
    return SelectTarget(pc, targets, index)
end

local function PollStickCycle(pc)
    if pc == nil then
        return false
    end

    if IsActualRightShoulderPressed == nil or not IsActualRightShoulderPressed() then
        pc._aq_target_cycle_stick_dir = nil
        return false
    end

    if IsStickCycleReleased() then
        pc._aq_target_cycle_stick_dir = nil
        return false
    end

    local dir = GetStickCycleDir()
    if dir == nil then
        return true
    end

    if pc._aq_target_cycle_stick_dir == nil then
        pc._aq_target_cycle_stick_dir = dir
        TryCycleDir(pc, dir)
    end

    return true
end

local function StopCycleMovement(pc)
    if pc == nil then
        return
    end

    if pc.locomotor ~= nil then
        pc.locomotor:Stop()
    end
    if pc.ClearRemotePredictData ~= nil then
        pc:ClearRemotePredictData(true)
    end
    pc.directwalking = false
    pc.dragwalking = false
    pc.predictwalking = false
end

local function IsAnchorMoved(pc)
    if pc == nil
        or pc._aq_target_cycle_anchor_x == nil
        or pc._aq_target_cycle_anchor_z == nil
        or pc.inst == nil
        or pc.inst.Transform == nil then
        return false
    end

    local x, _, z = pc.inst.Transform:GetWorldPosition()
    local dx = x - pc._aq_target_cycle_anchor_x
    local dz = z - pc._aq_target_cycle_anchor_z
    return dx * dx + dz * dz > CYCLE_RESUME_DISTANCE_SQ
end

local function MaintainSelection(pc)
    if pc == nil or pc._aq_target_cycle_target == nil then
        return
    end

    local target = pc._aq_target_cycle_target
    if GetNow() > (pc._aq_target_cycle_hold_until or 0)
        or IsAnchorMoved(pc)
        or IsCycleStateBlocked(pc)
        or not IsCandidateTarget(pc, target) then

        Clear(pc)
        return
    end

    pc.controller_target = target
    pc.controller_target_action = GetTargetAction(pc, target)
    pc.controller_target_age = 0
end

local function PatchPlayerController(pc)
    if pc == nil or pc._aq_target_cycle_patched then
        return
    end
    pc._aq_target_cycle_patched = true
    if DEBUG_CYCLE then
        print("[AQ target_cycle] patch playercontroller")
    end

    local old_UpdateControllerTargets = pc.UpdateControllerTargets
    if old_UpdateControllerTargets ~= nil then
        pc.UpdateControllerTargets = function(self, dt, ...)
            local result = old_UpdateControllerTargets(self, dt, ...)
            PollStickCycle(self)
            MaintainSelection(self)
            return result
        end
    end

    local old_OnUpdate = pc.OnUpdate
    if old_OnUpdate ~= nil then
        pc.OnUpdate = function(self, dt, ...)
            local result = old_OnUpdate(self, dt, ...)
            if IsCycleComboHeld(self) then
                PollStickCycle(self)
                StopCycleMovement(self)
            end
            MaintainSelection(self)
            return result
        end
    end

    local old_DoDirectWalking = pc.DoDirectWalking
    if old_DoDirectWalking ~= nil then
        pc.DoDirectWalking = function(self, dt, ...)
            if IsCycleComboHeld(self) then
                PollStickCycle(self)
                StopCycleMovement(self)
                return true
            end
            return old_DoDirectWalking(self, dt, ...)
        end
    end

    local old_DoPredictWalking = pc.DoPredictWalking
    if old_DoPredictWalking ~= nil then
        pc.DoPredictWalking = function(self, dt, ...)
            if IsCycleComboHeld(self) then
                PollStickCycle(self)
                StopCycleMovement(self)
                return true
            end
            return old_DoPredictWalking(self, dt, ...)
        end
    end

    local old_DoDoubleTapDir = pc.DoDoubleTapDir
    if old_DoDoubleTapDir ~= nil then
        pc.DoDoubleTapDir = function(self, allowaction, ...)
            if IsCycleComboHeld(self) then
                if self.doubletapmem ~= nil then
                    self.doubletapmem.down = false
                    self.doubletapmem.t = nil
                    self.doubletapmem.dir = nil
                end
                return
            end
            return old_DoDoubleTapDir(self, allowaction, ...)
        end
    end

    local old_DoBoatSteering = pc.DoBoatSteering
    if old_DoBoatSteering ~= nil then
        pc.DoBoatSteering = function(self, dt, ...)
            if IsCycleComboHeld(self) then
                PollStickCycle(self)
                return true
            end
            return old_DoBoatSteering(self, dt, ...)
        end
    end
end

return
{
    Clear = Clear,
    PollStickCycle = PollStickCycle,
    PatchPlayerController = PatchPlayerController,
    TryControl = TryControl,
}
end

return MakeControllerTargetCycle
