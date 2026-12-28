local function MakeControllerPatch(deps)
local G = deps.G
local TRIGGER_BUTTON = deps.TRIGGER_BUTTON
local ENABLE_BATCH_CRAFT = deps.ENABLE_BATCH_CRAFT
local Text = deps.Text
local SafeRawGet = deps.SafeRawGet
local GetPresetControls = deps.GetPresetControls
local IsControllerMoveControl = deps.IsControllerMoveControl
local IsControllerInspectControl = deps.IsControllerInspectControl
local IsControllerDPadUpControl = deps.IsControllerDPadUpControl
local IsActualLeftShoulderPressed = deps.IsActualLeftShoulderPressed
local IsActualRightShoulderPressed = deps.IsActualRightShoulderPressed
local NoteControllerControl = deps.NoteControllerControl
local IsControllerActive = deps.IsControllerActive
local AddPlayerPostInit = deps.AddPlayerPostInit
local AddClassPostConstruct = deps.AddClassPostConstruct
local COMBO_INSPECT_GRACE_TIME = 0.65
local combo_inspect_state =
{
    active = false,
    suppress_until = -999,
}

local function GetNow()
    return G.GetTime ~= nil and G.GetTime() or nil
end

local function IsAnyShoulderPressed()
    return (IsActualLeftShoulderPressed ~= nil and IsActualLeftShoulderPressed())
        or (IsActualRightShoulderPressed ~= nil and IsActualRightShoulderPressed())
end

local function GetGlobal(name)
    return SafeRawGet ~= nil and SafeRawGet(G, name) or G[name]
end

local function IsControlPressedByNames(names)
    if names == nil then
        return false
    end

    for _, name in ipairs(names) do
        local control = GetGlobal(name)
        if control ~= nil then
            if G.TheInput ~= nil
                and G.TheInput.IsControlPressed ~= nil
                and G.TheInput:IsControlPressed(control) then

                return true
            end

            if G.TheSim ~= nil
                and G.TheSim.GetDigitalControl ~= nil
                and G.TheSim:GetDigitalControl(control) then

                return true
            end
        end
    end

    return false
end

local function IsDPadUpPressed()
    return GetPresetControls ~= nil and IsControlPressedByNames(GetPresetControls("dpad_up"))
end

local function MarkComboInspectSuppressed(pc)
    local now = GetNow()
    if now == nil then
        return
    end

    combo_inspect_state.active = true
    combo_inspect_state.suppress_until = now + COMBO_INSPECT_GRACE_TIME

    if pc ~= nil then
        pc._aq_controller_suppress_inspect_until = combo_inspect_state.suppress_until
    end
end

local function IsComboInspectSuppressed()
    local now = GetNow()
    if now == nil then
        return false
    end

    if combo_inspect_state.active then
        if IsAnyShoulderPressed() then
            combo_inspect_state.suppress_until = now + COMBO_INSPECT_GRACE_TIME
            return true
        end

        if now <= combo_inspect_state.suppress_until then
            return true
        end

        combo_inspect_state.active = false
        return false
    end

    return now <= combo_inspect_state.suppress_until
end

local function GetLocalPlayerController()
    return G.ThePlayer ~= nil
        and G.ThePlayer.components ~= nil
        and G.ThePlayer.components.playercontroller
        or nil
end

local function ShouldSuppressInventoryInspectControl(control, down)
    local is_dpad_up = IsControllerDPadUpControl(control)
    local is_inspect = IsControllerInspectControl ~= nil and IsControllerInspectControl(control)
    if not is_dpad_up and not is_inspect then
        return false
    end

    local pc = GetLocalPlayerController()
    if down and is_dpad_up and IsAnyShoulderPressed() then
        if pc ~= nil
            and G.AQ_CONTROLLER_DEPLOY ~= nil
            and G.AQ_CONTROLLER_DEPLOY.TrySettingControl ~= nil
            and G.AQ_CONTROLLER_DEPLOY.TrySettingControl(pc, control, down) then

            MarkComboInspectSuppressed(pc)
        end

        return true
    end

    if IsComboInspectSuppressed() then
        return true
    end

    return false
end

local function PatchInventoryInspectControl(widget_class)
    if widget_class == nil or widget_class._aq_controller_combo_inspect_patched then
        return
    end
    widget_class._aq_controller_combo_inspect_patched = true

    local old_OnControl = widget_class.OnControl
    widget_class.OnControl = function(self, control, down, ...)
        if ShouldSuppressInventoryInspectControl(control, down) then
            return true
        end

        if old_OnControl ~= nil then
            return old_OnControl(self, control, down, ...)
        end
    end
end

local function PatchPlayerController(pc)
    if pc == nil or pc._aq_controller_rb_compat_patched then
        return
    end

    pc._aq_controller_rb_compat_patched = true

    if G.AQ_CONTROLLER_BUTTON_DEBUG ~= nil then
        G.AQ_CONTROLLER_BUTTON_DEBUG.Start(pc.inst)
    end

    if G.AQ_CONTROLLER_TARGET_CYCLE ~= nil and G.AQ_CONTROLLER_TARGET_CYCLE.PatchPlayerController ~= nil then
        G.AQ_CONTROLLER_TARGET_CYCLE.PatchPlayerController(pc)
    end

    local old_OnControl = pc.OnControl
    pc._aq_old_OnControl = old_OnControl

    pc.OnControl = function(self, control, down, ...)
        if self._aq_force_native_oncontrol then
            return old_OnControl(self, control, down, ...)
        end

        if NoteControllerControl ~= nil then
            NoteControllerControl(control, down)
        end

        if G.AQ_CONTROLLER_DEPLOY ~= nil and G.AQ_CONTROLLER_DEPLOY.NoteControl ~= nil then
            G.AQ_CONTROLLER_DEPLOY.NoteControl(control, down)
        end

        if IsControllerActive ~= nil and not IsControllerActive() then
            return old_OnControl(self, control, down, ...)
        end

        if G.AQ_CONTROLLER_BUTTON_DEBUG ~= nil then
            G.AQ_CONTROLLER_BUTTON_DEBUG.DebugFromOnControl(self.inst, control, down)
        end

        if G.AQ_CONTROLLER_TARGET_CYCLE ~= nil and G.AQ_CONTROLLER_TARGET_CYCLE.TryControl(self, control, down) then
            return true
        end

        if down
            and IsControllerMoveControl(control)
            and G.AQ_CONTROLLER_TARGET_CYCLE ~= nil
            and G.AQ_CONTROLLER_TARGET_CYCLE.Clear ~= nil then

            G.AQ_CONTROLLER_TARGET_CYCLE.Clear(self)
        end

        if ShouldSuppressInventoryInspectControl(control, down) then
            return true
        end

        if down and IsControllerMoveControl(control) then
            if G.AQ_CONTROLLER_AUTO_COOKING ~= nil then
                G.AQ_CONTROLLER_AUTO_COOKING.Stop(self, "autocook_stop_move", false)
            end
            if not G.AQ_CONTROLLER_DEPLOY.ForceStopActionQueue(self, Text("action_cancel_by_move"), false) then
                G.AQ_CONTROLLER_DEPLOY.StopPreviewAndRestore(self, Text("deploy_interrupt_cleanup"), false)
            end
        end

        if down and IsControllerDPadUpControl(control) then
            if G.AQ_CONTROLLER_ANNOUNCE ~= nil then
                G.AQ_CONTROLLER_ANNOUNCE.NoteDPadUp()
            end
        end

        if G.AQ_CONTROLLER_AUTO_COOKING ~= nil and G.AQ_CONTROLLER_AUTO_COOKING.TryControl(self, control, down) then
            return
        end

        if G.AQ_CONTROLLER_BATCH_CRAFT ~= nil and G.AQ_CONTROLLER_BATCH_CRAFT.TryControl(self, control, down) then
            return
        end

        if G.AQ_CONTROLLER_ANNOUNCE ~= nil and G.AQ_CONTROLLER_ANNOUNCE.TryInspect(self, control, down) then
            return
        end

        return old_OnControl(self, control, down, ...)
    end

    local old_DoControllerInspectButton = pc.DoControllerInspectButton
    if old_DoControllerInspectButton ~= nil then
        pc.DoControllerInspectButton = function(self, target, ...)
            local now = GetNow()
            if IsComboInspectSuppressed()
                or (now ~= nil
                    and self._aq_controller_suppress_inspect_until ~= nil
                    and now <= self._aq_controller_suppress_inspect_until) then

                return
            end

            return old_DoControllerInspectButton(self, target, ...)
        end
    end

    local old_DoControllerActionButton = pc.DoControllerActionButton
    pc._aq_old_DoControllerActionButton = old_DoControllerActionButton

    pc.DoControllerActionButton = function(self, ...)
        if self._aq_force_native_controller_action then
            return old_DoControllerActionButton(self, ...)
        end

        if IsControllerActive ~= nil and not IsControllerActive() then
            return old_DoControllerActionButton(self, ...)
        end

        if G.AQ_CONTROLLER_ACTION_QUEUE.ShouldPrioritizeDeploy(self) and G.AQ_CONTROLLER_DEPLOY.TryDeploy(self) then
            return
        end

        if (TRIGGER_BUTTON == "action" or TRIGGER_BUTTON == "both")
            and G.AQ_CONTROLLER_ACTION_QUEUE.TryControl(self, false, nil) then

            return
        end

        if G.AQ_CONTROLLER_DEPLOY.TryDeploy(self) then
            return
        end

        return old_DoControllerActionButton(self, ...)
    end

    local old_DoControllerAltActionButton = pc.DoControllerAltActionButton
    pc.DoControllerAltActionButton = function(self, target, ...)
        if IsControllerActive ~= nil and not IsControllerActive() then
            return old_DoControllerAltActionButton(self, target, ...)
        end

        if G.AQ_CONTROLLER_DEPLOY.TryTill ~= nil and G.AQ_CONTROLLER_DEPLOY.TryTill(self) then
            return
        end

        if G.AQ_CONTROLLER_ACTION_QUEUE.TryCancelByAltAction(self) then
            return
        end

        if (TRIGGER_BUTTON == "alt" or TRIGGER_BUTTON == "both")
            and G.AQ_CONTROLLER_ACTION_QUEUE.TryControl(self, true, target) then

            return
        end

        return old_DoControllerAltActionButton(self, target, ...)
    end
end

if AddClassPostConstruct ~= nil then
    AddClassPostConstruct("widgets/controls", PatchInventoryInspectControl)
    AddClassPostConstruct("widgets/inventorybar", PatchInventoryInspectControl)
    AddClassPostConstruct("widgets/itemslot", PatchInventoryInspectControl)
    AddClassPostConstruct("widgets/invslot", PatchInventoryInspectControl)
    AddClassPostConstruct("widgets/itemtile", PatchInventoryInspectControl)
end

AddPlayerPostInit(function(inst)
    inst:DoTaskInTime(0, function()
        if G.ThePlayer ~= nil
            and inst == G.ThePlayer
            and inst.components ~= nil
            and inst.components.playercontroller ~= nil then

            if ENABLE_BATCH_CRAFT and G.AQ_CONTROLLER_BATCH_CRAFT ~= nil then
                G.AQ_CONTROLLER_BATCH_CRAFT.PatchBuilderForCraftRecord(inst)
            end
            PatchPlayerController(inst.components.playercontroller)
        end
    end)
end)

return
{
    PatchPlayerController = PatchPlayerController,
}
end

return MakeControllerPatch
