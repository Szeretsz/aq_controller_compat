local function MakeControllerActionQueue(deps)
local G = deps.G
local ENABLE_CONTROLLER_ACTION_QUEUE = deps.ENABLE_CONTROLLER_ACTION_QUEUE
local ENABLE_CONTROLLER_DEPLOY = deps.ENABLE_CONTROLLER_DEPLOY
local UNSELECTABLE_TAGS = deps.UNSELECTABLE_TAGS
local TALL_TREE_PREFABS = deps.TALL_TREE_PREFABS
local SafeRawGet = deps.SafeRawGet
local IsValidEntity = deps.IsValidEntity
local IsCurrentAnim = deps.IsCurrentAnim
local TableHasAnyValue = deps.TableHasAnyValue
local CountTableValues = deps.CountTableValues
local GetActionDisplayText = deps.GetActionDisplayText
local Text = deps.Text
local SayByPlayer = deps.SayByPlayer
local SayControllerTip = deps.SayControllerTip
local FormatActionQueueProgress = deps.FormatActionQueueProgress
local SayActionQueueProgress = deps.SayActionQueueProgress
local AdvanceActionQueueProgress = deps.AdvanceActionQueueProgress
local RestoreControllerGeometricBypass = deps.RestoreControllerGeometricBypass
local ForceRestoreGeometricSnapBypass = deps.ForceRestoreGeometricSnapBypass
local IsActualLeftShoulderPressed = deps.IsActualLeftShoulderPressed
local IsBatchAltModifierPressed = deps.IsBatchAltModifierPressed
local IsGeometricBypassActive = deps.IsGeometricBypassActive

local function SelectIfSameAction(aq, ent, rightclick, action)
    if not IsValidEntity(ent) or aq:IsSelectedEntity(ent) then
        return false
    end

    local act, real_rightclick = aq:GetAction(ent, rightclick)

    -- 右肩键+B 是“副动作队列”，必须严格要求当前目标真的存在 B/右键动作。
    -- ActionQueue 原 GetAction 在 rightclick=true 时仍可能回退到 allclick/leftclick，
    -- 例如斧子对树会回退出 CHOP；这里禁止这种回退，避免右肩键+B变成左肩键+A。
    if rightclick and not real_rightclick then
        return false
    end

    if act ~= nil and act.action == action then
        aq:SelectEntity(ent, real_rightclick)
        return true
    end

    return false
end

local function SelectNearbySameTargets(aq, rightclick, click_info)
    local info = click_info or aq.last_click
    if info == nil
        or info.prefab == nil
        or info.pos == nil
        or info.action == nil then

        return false
    end

    local x, y, z = info.pos:Get()
    local range = aq.double_click_range or 15
    local selected_any = false

    -- 石果灌木：区分采摘状态和砸碎状态
    if info.prefab == "rock_avocado_bush"
        and (info.action == G.ACTIONS.PICK or info.action == G.ACTIONS.SCYTHE)
        and info.AnimState ~= nil then

        local target_anim = info.AnimState:IsCurrentAnimation("idle3") and "idle3" or "idle4"

        for _, ent in pairs(G.TheSim:FindEntities(x, 0, z, range, nil, UNSELECTABLE_TAGS)) do
            if ent.prefab == "rock_avocado_bush"
                and IsCurrentAnim(ent, target_anim)
                and SelectIfSameAction(aq, ent, rightclick, info.action) then

                selected_any = true
            end
        end

    -- 高大树：如果第一次选的是大树，只批量选择同类大树
    elseif TALL_TREE_PREFABS[info.prefab]
        and info.action == G.ACTIONS.CHOP
        and info.AnimState ~= nil
        and (
            info.AnimState:IsCurrentAnimation("sway1_loop_tall")
            or info.AnimState:IsCurrentAnimation("sway2_loop_tall")
        ) then

        for _, ent in pairs(G.TheSim:FindEntities(x, 0, z, range, nil, UNSELECTABLE_TAGS)) do
            if ent.prefab == info.prefab
                and IsCurrentAnim(ent, "sway1_loop_tall", "sway2_loop_tall")
                and SelectIfSameAction(aq, ent, false, info.action) then

                selected_any = true
            end
        end

    -- 高大大理石树
    elseif info.prefab == "marbleshrub"
        and info.action == G.ACTIONS.MINE
        and info.AnimState ~= nil
        and info.AnimState:IsCurrentAnimation("idle_tall") then

        for _, ent in pairs(G.TheSim:FindEntities(x, 0, z, range, nil, UNSELECTABLE_TAGS)) do
            if ent.prefab == "marbleshrub"
                and IsCurrentAnim(ent, "idle_tall")
                and SelectIfSameAction(aq, ent, false, info.action) then

                selected_any = true
            end
        end

    -- 施肥：肥料拿在手上时，不按 prefab 限制，只选择附近所有当前可执行 FERTILIZE 的目标。
    -- 这样不同作物 prefab 的枯萎植物也能一起进入队列。
    elseif info.action == G.ACTIONS.FERTILIZE then
        for _, ent in pairs(G.TheSim:FindEntities(x, 0, z, range, nil, UNSELECTABLE_TAGS)) do
            if SelectIfSameAction(aq, ent, rightclick, info.action) then
                selected_any = true
            end
        end

    -- 普通情况：同 prefab + 同 action
    else
        for _, ent in pairs(G.TheSim:FindEntities(x, 0, z, range, nil, UNSELECTABLE_TAGS)) do
            local mod_match = aq.CanModCherryPick ~= nil and aq:CanModCherryPick(ent)

            if IsValidEntity(ent)
                and not aq:IsSelectedEntity(ent)
                and (ent.prefab == info.prefab or mod_match) then

                if SelectIfSameAction(aq, ent, rightclick, info.action) then
                    selected_any = true
                end
            end
        end
    end

    return selected_any
end

local function CleanupActionThread(self, finish, ...)
    self._controller_deploy_thread_active = false
    -- 所有队列清理路径都必须同时清理预览和恢复几何吸附。
    -- 如果是移动/B键/工具损坏等强制中止，还要同步清除行为学选中实体的高亮。
    local force_clear_selected = self._controller_force_clear_selected_on_clear == true
    if force_clear_selected then
        G.AQ_CONTROLLER_DEPLOY.ClearActionSelection(self)
    end
    if G.AQ_CONTROLLER_DEPLOY.HasPreview() then
        G.AQ_CONTROLLER_DEPLOY.ClearPreview(self.inst, true)
    end
    RestoreControllerGeometricBypass(self)
    ForceRestoreGeometricSnapBypass()
    local action_info = self._controller_action_queue_info
    if action_info ~= nil and not force_clear_selected then
        if (action_info.done or 0) >= (action_info.total or 0) then
            if not action_info.finished_said then
                action_info.finished_said = true
                SayActionQueueProgress(self, true, "完成")
            end
        else
            SayActionQueueProgress(self, true, "中止")
        end
    end

    local result = finish(self, ...)
    self._controller_action_queue_info = nil
    if force_clear_selected then
        self._controller_force_clear_selected_on_clear = nil
    end
    return result
end

-- RB3 5.0 ClearActionThread kills the coroutine. A running job must
-- return to the scheduler with its coroutine intact.
local function FinishControllerJob(aq)
    if type(aq.FinishJob) == "function" then
        return CleanupActionThread(aq, aq.FinishJob)
    end
    return aq:ClearActionThread()
end

local function PatchActionQueuer(aq)
    if aq == nil or aq._controller_rb_cherrypick_patched then
        return
    end

    aq._controller_rb_cherrypick_patched = true

    if aq.DeselectEntity ~= nil and not aq._controller_progress_deselect_patched then
        aq._controller_progress_deselect_patched = true
        local old_DeselectEntity = aq.DeselectEntity
        aq.DeselectEntity = function(self, ent, ...)
            local had_selected = self.IsSelectedEntity ~= nil and self:IsSelectedEntity(ent)
            local result = old_DeselectEntity(self, ent, ...)
            if had_selected and self._controller_action_queue_info ~= nil and not self._controller_suppress_progress_tip then
                AdvanceActionQueueProgress(self)
            end
            return result
        end
    end

    local old_ClearActionThread = aq.ClearActionThread
    aq.ClearActionThread = function(self, ...)
        return CleanupActionThread(self, old_ClearActionThread, ...)
    end

    if aq.WaitToolReEquip ~= nil and not aq._controller_wait_tool_reequip_patched then
        aq._controller_wait_tool_reequip_patched = true
        local old_WaitToolReEquip = aq.WaitToolReEquip
        aq.WaitToolReEquip = function(self, ...)
            local missing_before = self.GetEquippedItemInHand ~= nil
                and not self:GetEquippedItemInHand()
                and not self.inst:HasTag("wereplayer")

            local result = old_WaitToolReEquip(self, ...)

            -- 原行为学在工具损坏后只等待重新装备；如果背包里没有可替换工具，
            -- selected_ents 会继续保留高亮。这里在等待后仍未重新装备时，主动终止队列并清除高亮。
            if missing_before
                and self.GetEquippedItemInHand ~= nil
                and not self:GetEquippedItemInHand()
                and not self.inst:HasTag("wereplayer") then

                self._controller_force_clear_selected_on_clear = true
                G.AQ_CONTROLLER_DEPLOY.ClearActionSelection(self)
                RestoreControllerGeometricBypass(self)
                ForceRestoreGeometricSnapBypass()
                local info = self._controller_action_queue_info
                local progress_text = info ~= nil and ("，进度=" .. tostring(info.done or 0) .. "/" .. tostring(info.total or 0)) or ""
                SayControllerTip(self.inst, "action_tool_broken_stop", Text("action_tool_broken", {progress = progress_text}), 1.0)
                return false
            end

            return result
        end
    end

    function aq:ControllerRBCherryPickEntity(ent, rightclick)
        if not IsValidEntity(ent) then
            return false
        end

        -- 队列已经在执行时，吞掉本次肩键+A/B，避免重复插入队列
        if self.action_thread ~= nil then
            SayControllerTip(self.inst, "action_queue_busy", FormatActionQueueProgress(self, rightclick, "执行中"), 0.6)
            return true
        end

        local act, real_rightclick = self:GetAction(ent, rightclick)

        -- 右肩键+B 只允许真正的副动作。
        -- 如果 B 本身不能对该目标交互，不允许回退到 A/左键动作。
        if rightclick and not real_rightclick then
            SayControllerTip(self.inst, "action_no_real_alt", Text("action_no_real_alt"), 1.0)
            return false
        end

        if act == nil then
            SayControllerTip(self.inst, rightclick and "action_no_alt" or "action_no_main", Text(rightclick and "action_no_alt" or "action_no_main"), 1.0)
            return false
        end

        local action_text = GetActionDisplayText(act)
        SayControllerTip(self.inst, rightclick and "action_alt_prepare" or "action_main_prepare", Text(rightclick and "action_prepare_alt" or "action_prepare_main", {action = action_text}), 0.6)

        -- 肩键+单击 A/B：直接以当前手柄选中目标为中心，批量选择附近同类目标并执行。
        -- 这里使用独立 click_info，不再写入 self.last_click，避免污染行为学原版 Shift + 鼠标双击 CherryPick。
        local click_info =
        {
            prefab = ent.prefab,
            pos = ent:GetPosition(),
            action = act.action,
            time = G.GetTime ~= nil and G.GetTime() or 0,
            AnimState = ent.AnimState,
        }

        local selected_any = SelectNearbySameTargets(self, real_rightclick, click_info)

        if selected_any and TableHasAnyValue(self.selected_ents) then
            local selected_count = CountTableValues(self.selected_ents)
            self._controller_action_queue_info =
            {
                prefix = rightclick and "批量副动作" or "批量主动作",
                action_text = tostring(action_text),
                total = selected_count,
                done = 0,
                rightclick = rightclick,
                finished_said = false,
            }
            SayByPlayer(self.inst, Text(rightclick and "action_start_alt" or "action_start_main", {action = action_text, total = selected_count}))
            self._controller_force_clear_selected_on_clear = nil
            self:ApplyToSelection()
            return true
        end

        -- 没有找到可排队目标时，不接管原手柄动作
        SayControllerTip(self.inst, rightclick and "action_alt_no_targets" or "action_main_no_targets", Text(rightclick and "action_no_targets_alt" or "action_no_targets_main"), 1.0)
        return false
    end
end

local function StartControllerJob(aq, fn, thread_id)
    if aq == nil or aq.action_thread ~= nil then
        return false
    end

    PatchActionQueuer(aq)
    if type(aq.BeginJob) == "function" then
        -- RB3 initializes ghost state, placers and failure tracking here.
        -- It also calls FinishJob after this callback returns.
        local started = aq:BeginJob(function()
            fn()
            CleanupActionThread(aq, function() end)
        end)
        if not started then
            CleanupActionThread(aq, function() end)
        end
        return started
    end

    aq.action_thread = G.StartThread(function()
        fn()
        FinishControllerJob(aq)
    end, thread_id)
    return true
end

local function GetControllerTarget(pc, rightclick, explicit_target)
    if explicit_target ~= nil and IsValidEntity(explicit_target) then
        return explicit_target
    end

    if rightclick then
        if pc.GetControllerAltTarget ~= nil then
            return pc:GetControllerAltTarget()
        end

        return pc.controller_alt_target
    end

    if pc.GetControllerTarget ~= nil then
        return pc:GetControllerTarget()
    end

    return pc.controller_target
end

local function FindNearbyControllerActionTarget(pc, aq, rightclick)
    if pc == nil or pc.inst == nil or aq == nil or G.TheSim == nil then
        return nil
    end

    local inst = pc.inst
    if inst.GetPosition == nil then
        return nil
    end

    local pos = inst:GetPosition()
    local range = aq.double_click_range or 15
    local forward = G.AQ_CONTROLLER_DEPLOY.GetControllerFacingVectors(inst)
    local mathlib = SafeRawGet(G, "math")
    local best_ent = nil
    local best_score = nil

    for _, ent in pairs(G.TheSim:FindEntities(pos.x, 0, pos.z, range, nil, UNSELECTABLE_TAGS)) do
        if ent ~= inst and IsValidEntity(ent) then
            local act, real_rightclick = aq:GetAction(ent, rightclick)
            -- 兜底找目标时同样保持右肩键+B严格副动作，不允许找出只能 A 的目标。
            if act ~= nil and (not rightclick or real_rightclick) then
                local ent_pos = ent:GetPosition()
                local dx = ent_pos.x - pos.x
                local dz = ent_pos.z - pos.z
                local distsq = dx * dx + dz * dz
                local score = distsq

                -- 有朝向信息时，优先选择角色面前的可交互目标；避免拿着物品时 controller_target 为空导致完全无反应。
                if forward ~= nil and mathlib ~= nil and distsq > 0.0001 then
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

local function ShouldPrioritizeControllerDeploy(pc)
    if not ENABLE_CONTROLLER_DEPLOY then
        return false
    end

    if pc == nil or pc.inst == nil then
        return false
    end

    local inst = pc.inst
    local aq = inst.components ~= nil and inst.components.actionqueuer or nil
    if aq == nil then
        return false
    end

    local active_item = G.AQ_CONTROLLER_DEPLOY.GetActiveItem(pc, aq)
    if active_item == nil then
        return false
    end

    -- 肥料保留“目标批量动作优先”，否则会影响手持肥料对植物的批量施肥。
    if G.AQ_CONTROLLER_DEPLOY.IsFertilizerActiveItem(active_item) then
        return false
    end

    -- 树种、草根、浆果丛、墙、陷阱、地皮等可部署物，左肩键 + A 应优先进入部署/种植，
    -- 不应先对兔洞、容器、作物等环境实体生成 GIVE/STORE 等动作。
    return G.AQ_CONTROLLER_DEPLOY.IsDeployableActiveItem(active_item, inst)
end

local function ShouldSkip(pc, rightclick)
    if pc == nil or pc.inst == nil then
        return true
    end

    -- 主动作使用 LB+A；副动作按配置使用 RB+B 或 LB+B。
    if rightclick then
        if not IsBatchAltModifierPressed() then
            return true
        end
    else
        if not IsActualLeftShoulderPressed() then
            return true
        end
    end

    -- 建筑放置和 AOE 技能瞄准时不触发，避免影响建筑和技能。
    -- 注意：这里不再因为 deployplacer 或 active item 直接跳过，
    -- 这样手上拿着肥料、种子、食物等物品时，也能根据当前目标生成 FERTILIZE/GIVE/FEED 等批量动作。
    if pc.placer_recipe ~= nil then
        return true
    end

    if pc.IsAOETargeting ~= nil and pc:IsAOETargeting() then
        return true
    end

    return false
end

local function TryControllerActionQueue(pc, rightclick, explicit_target)
    if not ENABLE_CONTROLLER_ACTION_QUEUE then
        return false
    end

    if ShouldSkip(pc, rightclick) then
        return false
    end

    local inst = pc.inst
    local aq = inst.components ~= nil and inst.components.actionqueuer or nil

    if aq == nil then
        return false
    end

    if G.AQ_CONTROLLER_DEPLOY.HasPreview() then
        G.AQ_CONTROLLER_DEPLOY.ClearPreview(inst, true)
    end

    PatchActionQueuer(aq)

    if aq.ControllerRBCherryPickEntity == nil then
        return false
    end

    local target = GetControllerTarget(pc, rightclick, explicit_target)

    -- 有些 Switch 手柄映射下，手上拿着物品时 controller_target 可能为空；
    -- 这里兜底从玩家附近找一个当前确实能生成可排队动作的目标。
    if not IsValidEntity(target) then
        target = FindNearbyControllerActionTarget(pc, aq, rightclick)
    end

    if not IsValidEntity(target) then
        SayControllerTip(inst, rightclick and "action_alt_no_target" or "action_main_no_target", Text(rightclick and "action_no_target_alt" or "action_no_target_main"), 1.0)
        return false
    end

    return aq:ControllerRBCherryPickEntity(target, rightclick)
end

local function TryCancelControllerDeployByAltAction(pc)
    if pc == nil or pc.inst == nil then
        return false
    end

    local inst = pc.inst
    local aq = inst.components ~= nil and inst.components.actionqueuer or nil
    local has_preview = G.AQ_CONTROLLER_DEPLOY.HasPreview()
    local is_executing_preview = G.AQ_CONTROLLER_DEPLOY.IsExecuting()
    local is_controller_deploy_queue = aq ~= nil and aq._controller_deploy_thread_active == true
    local has_geo_bypass = IsGeometricBypassActive ~= nil and IsGeometricBypassActive()
    local has_action_queue = aq ~= nil and (aq.action_thread ~= nil or TableHasAnyValue(aq.selected_ents))
    local auto_cooking = G.AQ_CONTROLLER_AUTO_COOKING
    local has_auto_cooking = auto_cooking ~= nil and auto_cooking.IsRunning ~= nil and auto_cooking.IsRunning()

    if aq ~= nil and aq._controller_geometric_restore ~= nil then
        has_geo_bypass = true
    end

    -- B 键在本兼容层已有批量队列/预览/高亮时作为“取消队列”。
    -- 没有队列时仍交给原版，用于取消 placer、关闭界面、装备技能等。
    if not has_preview and not is_executing_preview and not is_controller_deploy_queue and not has_geo_bypass and not has_action_queue and not has_auto_cooking then
        return false
    end

    if has_auto_cooking then
        return auto_cooking.Stop(pc, "autocook_cancel_by_b", false)
    end

    if has_action_queue then
        return G.AQ_CONTROLLER_DEPLOY.ForceStopActionQueue(pc, Text("action_cancel_by_b"), false)
    end

    G.AQ_CONTROLLER_DEPLOY.StopPreviewAndRestore(pc, Text("deploy_cancel"), false)

    if aq ~= nil then
        aq._controller_deploy_thread_active = false
        RestoreControllerGeometricBypass(aq)
    end
    ForceRestoreGeometricSnapBypass()

    return true
end



--[[
    临时按键调试：强制开启。
    目的：测试物理手柄按键在当前 DST / Controller mod 环境下触发了哪些 CONTROL_XXX / CHANGE_CONTROL_XXX。
    注意：这是测试功能，确认映射后可以整段删除。
]]
-- 调试开关重新接回 modinfo.lua：controller_button_debug。
-- 开启后显示当前手柄按键触发的 DST CONTROL_XXX 与手柄 mod CHANGE_CONTROL_XXX。

return
{
    TryControl = TryControllerActionQueue,
    TryCancelByAltAction = TryCancelControllerDeployByAltAction,
    ShouldPrioritizeDeploy = ShouldPrioritizeControllerDeploy,
    PatchActionQueuer = PatchActionQueuer,
    FinishJob = FinishControllerJob,
    StartJob = StartControllerJob,
}
end

return MakeControllerActionQueue
