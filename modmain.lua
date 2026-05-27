local G = GLOBAL

local TRIGGER_BUTTON = GetModConfigData("trigger_button") or "both"
local CONTROLLER_PRESET_CONFIG = GetModConfigData("controller_preset") or "switch_tested"
local CONTROLLER_BUTTON_DEBUG_CONFIG = GetModConfigData("controller_button_debug")
local ENABLE_CONTROLLER_ACTION_QUEUE_CONFIG = GetModConfigData("enable_controller_action_queue")
local ENABLE_CONTROLLER_DEPLOY_CONFIG = GetModConfigData("enable_controller_deploy")
local ENABLE_BATCH_CRAFT_CONFIG = GetModConfigData("enable_batch_craft")
local ENABLE_ANNOUNCE_CONFIG = GetModConfigData("enable_announce")
local ENABLE_GEOMETRIC_BYPASS_CONFIG = GetModConfigData("enable_geometric_bypass")

local function IsConfigEnabled(value)
    return value == true or value == "true" or value == 1 or value == "1"
end

local function IsConfigEnabledDefaultTrue(value)
    if value == nil then
        return true
    end
    return IsConfigEnabled(value)
end

local ENABLE_CONTROLLER_ACTION_QUEUE = IsConfigEnabledDefaultTrue(ENABLE_CONTROLLER_ACTION_QUEUE_CONFIG)
local ENABLE_CONTROLLER_DEPLOY = IsConfigEnabledDefaultTrue(ENABLE_CONTROLLER_DEPLOY_CONFIG)
local ENABLE_BATCH_CRAFT = IsConfigEnabledDefaultTrue(ENABLE_BATCH_CRAFT_CONFIG)
local ENABLE_ANNOUNCE = IsConfigEnabledDefaultTrue(ENABLE_ANNOUNCE_CONFIG)
local ENABLE_GEOMETRIC_BYPASS = IsConfigEnabledDefaultTrue(ENABLE_GEOMETRIC_BYPASS_CONFIG)

local function IsControllerButtonDebugEnabled()
    return IsConfigEnabled(CONTROLLER_BUTTON_DEBUG_CONFIG)
end

local UNSELECTABLE_TAGS = {"DECOR", "FX", "INLIMBO", "NOCLICK", "player"}
local ANNOUNCE_SKIP_TAGS = {"DECOR", "FX", "INLIMBO", "NOCLICK"}

-- 集中管理手柄兼容层的提示文本。
-- 只集中“玩家可见提示”，不改变任何执行逻辑。
local TEXT =
{
    deploy_text_circle = "阵列：{size}圈 {mode}（中心算起）",
    deploy_text_grid = "阵列：{size}×{size} {mode}",
    setting_summary = "阵列设置：{text}",

    deploy_preview_clear = "批量预览：已清除",
    deploy_preview_empty = "批量预览：无可显示点位",
    deploy_preview_cancel_item = "批量预览：物品变化，已取消",
    deploy_preview_cancel_empty = "批量预览：点位失效，已取消",
    deploy_preview_failed = "批量预览：无法生成点位",
    deploy_preview_confirm = "批量预览：已确认，开始执行",
    deploy_preview_summary = "{prefix}{mode} 点位={total}{circle}{shown}；再次按左肩键+A确认",
    deploy_prepare = "批量放置：{mode} 0/{total}，准备点位",
    deploy_prepare_plant = "批量种植：{mode} 0/{total}，准备点位",
    deploy_begin = "批量放置：开始执行 0/{total}",
    deploy_progress = "{prefix}{done}/{total}",
    deploy_progress_retry = "批量种植：{done}/{total}（重试）",
    deploy_progress_sweep = "批量种植：{done}/{total}（补扫）",
    deploy_done_plant = "批量种植完成：发送={sent}",
    deploy_done_place = "批量放置完成：发送={sent} 跳过={skipped}",
    deploy_stop_plant = "批量种植中止：{reason}",
    deploy_stop_place = "批量放置中止：{reason}",
    deploy_queue_busy = "队列执行中：请等待当前批量操作完成",
    deploy_interrupt_cleanup = "移动打断：已停止批量操作并恢复几何吸附",
    deploy_cancel = "B键取消：已停止批量放置/种植并恢复几何吸附",

    plant_stage_prepare = "阶段0/4：准备圆形密铺",
    plant_stage_points = "点位={total} 间距={spacing}",
    plant_stage_geo_on = "阶段0/4：持续绕过几何吸附",
    plant_stage_geo_off = "阶段0/4：未检测到Ctrl绕过接口",
    plant_stage_geo_disabled = "阶段0/4：几何网格兼容已关闭",
    plant_stage_walk_center = "阶段1/4：移动到中心",
    plant_stage_main_path = "阶段1/4：开始主路径种植",
    plant_stage_main_done = "阶段1/4完成：成功={done} 待补={retry}",
    plant_stage_retry = "阶段2/4：重试{round} 剩余={left}",
    plant_stage_retry_done = "阶段2/4完成：本轮={count} 剩余={left}",
    plant_stage_sweep = "阶段3/4：全局补扫{round}",
    plant_stage_sweep_done = "阶段3/4完成：本轮={count}",
    plant_stage_sweep_total = "补种={count}",
    plant_stage_left = "剩余未种={left}",
    plant_stage_geo_restored = "阶段4/4：几何吸附状态已恢复",

    action_progress = "{prefix}：{action} {state} {done}/{total}",
    action_queue_running_main = "批量主动作：队列执行中",
    action_queue_running_alt = "批量副动作：队列执行中",
    action_cancel = "行为队列：已取消并清除高亮",
    action_cancel_by_b = "B键取消：已停止行为队列并清除高亮",
    action_cancel_by_move = "移动打断：已停止行为队列并清除高亮",
    action_tool_broken = "工具损坏：行为队列已停止并清除高亮{progress}",
    action_no_real_alt = "批量副动作：当前目标没有真实副动作",
    action_no_alt = "批量副动作：未识别到动作",
    action_no_main = "批量主动作：未识别到动作",
    action_prepare_alt = "批量副动作：识别到 {action}，正在统计目标",
    action_prepare_main = "批量主动作：识别到 {action}，正在统计目标",
    action_start_alt = "批量副动作：{action} 0/{total}，开始执行",
    action_start_main = "批量主动作：{action} 0/{total}，开始执行",
    action_no_target_alt = "批量副动作：未找到目标",
    action_no_target_main = "批量主动作：未找到目标",
    action_no_targets_alt = "批量副动作：附近没有同类目标",
    action_no_targets_main = "批量主动作：附近没有同类目标",

    craft_no_recipe = "批量制作：未记录配方，请先正常制作一次",
    craft_placer_recipe = "批量制作：建筑类配方请使用批量放置",
    craft_cannot_make = "批量制作：材料不足或配方不可制作",
    craft_start = "批量制作：开始 {product}",
    craft_progress = "批量制作：正在执行",
    craft_done = "批量制作结束：{product}，实际数量以物品栏为准",

    autocook_no_recipe = "自动做饭：未记录配方，请先正常做一次饭",
    autocook_start = "自动做饭：开始",
    autocook_stop = "自动做饭：停止",
    autocook_stop_move = "移动打断：已停止自动做饭",
    autocook_cancel_by_b = "B键取消：已停止自动做饭",
    autocook_no_cookpot = "自动做饭：附近没有可用烹饪锅",
    autocook_no_spicer = "自动做饭：附近没有可用调味站",
    autocook_no_masterchef = "自动做饭：没有大厨标签",
    autocook_harvest = "自动做饭：材料不足，进入收获模式",
    autocook_harvest_endless = "自动做饭：进入无尽收获模式",

    sculpt_no_table = "附近没有陶轮",
    sculpt_no_rocks = "石头不足，陶轮雕像需要 rocks",
    sculpt_no_base = "缺少 marble 或 cutstone",
    sculpt_start = "陶轮批量：开始 {product}",
    sculpt_check = "陶轮批量：检查材料与陶轮",
    sculpt_give_base = "陶轮批量：放入 {base}",
    sculpt_open_menu = "陶轮批量：打开陶轮制作栏",
    sculpt_direct_make = "尝试直接制作陶轮雕像",
    sculpt_make = "陶轮批量：发送制作",
    sculpt_wait_take = "陶轮批量：等待收取雕像",
    sculpt_drop = "陶轮批量：丢下雕像",
    sculpt_progress = "陶轮批量：已完成 ×{count}",
    sculpt_done = "陶轮批量制作 {product} ×{count}",

    announce_no_target = "宣告：未找到可宣告目标",
    announce_start = "宣告：发送目标信息",

    debug_enabled = "按键调试已开启",
}

local function Text(key, vars)
    local text = TEXT[key] or key
    if vars ~= nil then
        for k, v in pairs(vars) do
            text = string.gsub(text, "{" .. tostring(k) .. "}", tostring(v))
        end
    end
    return text
end

local TALL_TREE_PREFABS =
{
    evergreen = true,
    evergreen_sparse = true,
    deciduoustree = true,
    moon_tree = true,
    twiggytree = true,
    palmconetree = true,
}

local function TableHasAnyValue(t)
    if t == nil then
        return false
    end

    if G.next ~= nil then
        return G.next(t) ~= nil
    end

    for _ in pairs(t) do
        return true
    end

    return false
end

local function IsValidEntity(ent)
    return ent ~= nil
        and ent.Transform ~= nil
        and ent:IsValid()
        and not ent:HasTag("INLIMBO")
        and not ent:HasTag("NOCLICK")
end

local function SafeRawGet(tbl, key)
    if tbl == nil then
        return nil
    end

    if G.rawget ~= nil then
        return G.rawget(tbl, key)
    end

    return tbl[key]
end

local function SafePCall(fn, ...)
    local safe_pcall = SafeRawGet(G, "pcall")
    if safe_pcall ~= nil then
        return safe_pcall(fn, ...)
    end

    return true, fn(...)
end

-- 手柄映射预设。
-- switch_tested：按“按键映射.xlsx”中本机 Switch 手柄实测控制码设置；
-- safe：只保留最少、最稳定的控制码，降低其他界面或手柄映射中的误触概率。
local CONTROLLER_PRESETS =
{
    switch_tested =
    {
        left_shoulder =
        {
            "CONTROL_AXISALIGNEDPLACEMENT_TOGGLEMOD",
            "CONTROL_CAM_AND_INV_MODIFIER",
            "CONTROL_ROTATE_LEFT",
            "CONTROL_SCROLLBACK",
        },

        right_shoulder =
        {
            "CONTROL_ROTATE_RIGHT",
            "CONTROL_SCROLLFWD",
        },

        right_trigger =
        {
            "CONTROL_MAP_ZOOM_OUT",
            "CONTROL_MENU_R2",
            "CONTROL_OPEN_INVENTORY",
        },

        -- X 键在不同界面还可能触发 CONTROL_MENU_MISC_1 / CONTROL_PUTSTACK / CONTROL_SKIN_PRESETS。
        -- 环境宣告只接管 CONTROL_INSPECT，避免菜单、物品栏和皮肤界面误触发环境宣告。
        inspect =
        {
            "CONTROL_INSPECT",
        },

        dpad_up =
        {
            "CONTROL_FOCUS_UP",
            "CONTROL_INVENTORY_EXAMINE",
            "CONTROL_PRESET_DPAD_UP",
        },

        -- 阵列设置只用原始 D-pad 数字输入兜底，避免摇杆/菜单方向键误触。
        dpad_up_raw =
        {
            "CONTROL_PRESET_DPAD_UP",
        },

        move =
        {
            "CONTROL_MOVE_UP",
            "CONTROL_MOVE_DOWN",
            "CONTROL_MOVE_LEFT",
            "CONTROL_MOVE_RIGHT",
        },
    },

    safe =
    {
        left_shoulder =
        {
            "CONTROL_CAM_AND_INV_MODIFIER",
        },

        right_shoulder =
        {
            "CONTROL_ROTATE_RIGHT",
        },

        right_trigger =
        {
            "CONTROL_OPEN_INVENTORY",
        },

        inspect =
        {
            "CONTROL_INSPECT",
        },

        dpad_up =
        {
            "CONTROL_PRESET_DPAD_UP",
        },

        dpad_up_raw =
        {
            "CONTROL_PRESET_DPAD_UP",
        },

        move =
        {
            "CONTROL_MOVE_UP",
            "CONTROL_MOVE_DOWN",
            "CONTROL_MOVE_LEFT",
            "CONTROL_MOVE_RIGHT",
        },
    },
}

local function GetControllerPresetName()
    if CONTROLLER_PRESETS[CONTROLLER_PRESET_CONFIG] ~= nil then
        return CONTROLLER_PRESET_CONFIG
    end
    return "switch_tested"
end

local function GetControllerPreset()
    return CONTROLLER_PRESETS[GetControllerPresetName()] or CONTROLLER_PRESETS.switch_tested
end

local function GetPresetControls(key)
    local preset = GetControllerPreset()
    return preset[key] or {}
end
local geometric_ctrl_mode_cache = nil

local function GetGeometricPlacementCtrlMode()
    -- Geometric Placement 的 CTRL 配置含义：
    -- false：网格默认开启，按住 Ctrl 临时关闭吸附；
    -- true ：网格默认关闭，按住 Ctrl 临时开启吸附。
    if geometric_ctrl_mode_cache ~= nil then
        return geometric_ctrl_mode_cache
    end

    local mod_ids =
    {
        "workshop-351325790",  -- Geometric Placement，手柄 mod 兼容表里使用的 ID
        "workshop-356043883",  -- 部分订阅/旧版页面可能出现的 ID
        "workshop-2901979304", -- Geometric Placement [All Clients]
    }

    local known = SafeRawGet(G, "KnownModIndex")
    local get_config = SafeRawGet(G, "GetModConfigData")

    for _, mod_id in ipairs(mod_ids) do
        local enabled = true
        if known ~= nil and known.IsModEnabled ~= nil then
            local ok_enabled, result = SafePCall(function()
                return known:IsModEnabled(mod_id)
            end)
            enabled = ok_enabled and result == true
        end

        if enabled and get_config ~= nil then
            local ok_config, value = SafePCall(function()
                return get_config("CTRL", mod_id)
            end)
            if ok_config and type(value) == "boolean" then
                geometric_ctrl_mode_cache = value
                return value
            end
        end
    end

    -- 几何网格默认配置是 CTRL=false，即网格默认开启、按住 Ctrl 临时关闭。
    geometric_ctrl_mode_cache = false
    return false
end

local geometric_bypass_state =
{
    input = nil,
    original_IsKeyDown = nil,
    depth = 0,
}

local function IsControllerCtrlKey(key)
    local key_ctrl = SafeRawGet(G, "KEY_CTRL")
    local key_lctrl = SafeRawGet(G, "KEY_LCTRL")
    local key_rctrl = SafeRawGet(G, "KEY_RCTRL")
    return key ~= nil and (key == key_ctrl or key == key_lctrl or key == key_rctrl)
end

local function ForceRestoreGeometricSnapBypass()
    local state = geometric_bypass_state
    local input = state.input or SafeRawGet(G, "TheInput")
    local original = state.original_IsKeyDown

    if input ~= nil then
        original = original or input._aq_controller_geo_original_IsKeyDown
        if original ~= nil and type(original) == "function" then
            input.IsKeyDown = original
        end
        input._aq_controller_geo_original_IsKeyDown = nil
        input._aq_controller_geo_bypass_active = nil
    end

    state.input = nil
    state.original_IsKeyDown = nil
    state.depth = 0
    return original ~= nil
end

local function BeginGeometricSnapBypass()
    if not ENABLE_GEOMETRIC_BYPASS then
        return nil
    end

    -- 在整个批量种植线程期间伪造 Ctrl 状态，而不是只在单次 SendAction 时伪造。
    -- 这里使用“引用计数 + 原始函数全局保存”，避免嵌套绕过后恢复到另一个伪造函数，
    -- 也避免移动打断 / KillThreadsWithID 时让游戏一直停留在“按住 Ctrl”的状态。
    local input = SafeRawGet(G, "TheInput")
    if input == nil or type(input.IsKeyDown) ~= "function" then
        return nil
    end

    local ctrl_turns_grid_on = GetGeometricPlacementCtrlMode()
    local forced_ctrl_down = not ctrl_turns_grid_on
    local state = geometric_bypass_state

    if state.depth <= 0 then
        state.input = input
        state.original_IsKeyDown = input._aq_controller_geo_original_IsKeyDown or input.IsKeyDown
        input._aq_controller_geo_original_IsKeyDown = state.original_IsKeyDown
        input._aq_controller_geo_bypass_active = true

        input.IsKeyDown = function(self, key, ...)
            if IsControllerCtrlKey(key) then
                return forced_ctrl_down
            end
            return state.original_IsKeyDown(self, key, ...)
        end
    end

    state.depth = state.depth + 1

    local restored = false
    return function()
        if restored then
            return
        end
        restored = true

        state.depth = (state.depth or 1) - 1
        if state.depth <= 0 then
            ForceRestoreGeometricSnapBypass()
        end
    end
end

local function RestoreControllerGeometricBypass(aq)
    local restored = false

    if aq ~= nil and aq._controller_geometric_restore ~= nil then
        local restore = aq._controller_geometric_restore
        aq._controller_geometric_restore = nil
        local ok = SafePCall(function()
            restore()
        end)
        restored = ok == true
    end

    -- 兜底强制恢复。移动打断时，种植线程可能已被 KillThreadsWithID 杀掉，
    -- 仅依赖线程末尾的 restore 不可靠。
    if ForceRestoreGeometricSnapBypass() then
        restored = true
    end

    return restored
end

local function WithGeometricSnapBypassed(fn)
    -- 单次兜底：普通部署函数仍可单独绕过几何吸附。
    -- 注意：批量种植线程会在更外层持续开启 BeginGeometricSnapBypass。
    -- 使用 SafePCall 确保 fn 内部报错时也一定恢复 TheInput:IsKeyDown，
    -- 避免几何网格吸附状态被长期卡住。
    local restore = BeginGeometricSnapBypass()
    local ok, a, b, c, d = SafePCall(fn)

    if restore ~= nil then
        restore()
    else
        -- 即使 BeginGeometricSnapBypass 失败，也做一次兜底恢复，防止历史残留。
        ForceRestoreGeometricSnapBypass()
    end

    if not ok then
        local printer = SafeRawGet(G, "print")
        if printer ~= nil then
            printer("[AQ Controller Compat] WithGeometricSnapBypassed error:", tostring(a))
        end
        return nil
    end

    return a, b, c, d
end


local IsControlPressedByNames

local function IsActualLeftShoulderPressed()
    -- 物理左肩键 L / LB。
    -- 控制码来自当前手柄映射预设；默认 Switch 实测映射见 CONTROLLER_PRESETS.switch_tested。
    return IsControlPressedByNames(GetPresetControls("left_shoulder"))
end

local function IsRBPressed()
    -- 旧函数名兼容别名。
    -- 历史代码里的“RB 映射键”在当前 Switch 手柄环境下实际对应物理左肩键。
    -- 新代码应优先调用 IsActualLeftShoulderPressed()。
    return IsActualLeftShoulderPressed()
end

function IsControlPressedByNames(names)
    if names == nil then
        return false
    end

    for _, name in ipairs(names) do
        local control = SafeRawGet(G, name)
        if control ~= nil then
            if G.TheInput ~= nil and G.TheInput.IsControlPressed ~= nil and G.TheInput:IsControlPressed(control) then
                return true
            end

            if G.TheSim ~= nil and G.TheSim.GetDigitalControl ~= nil and G.TheSim:GetDigitalControl(control) then
                return true
            end
        end
    end

    return false
end

local function IsActualRightShoulderPressed()
    -- 物理右肩键 R / RB。
    -- 控制码来自当前手柄映射预设；默认 Switch 实测映射见 CONTROLLER_PRESETS.switch_tested。
    return IsControlPressedByNames(GetPresetControls("right_shoulder"))
end


local function IsControlValueInNames(control, names)
    if control == nil or names == nil then
        return false
    end

    for _, name in ipairs(names) do
        local value = SafeRawGet(G, name)
        if value ~= nil and control == value then
            return true
        end
    end

    return false
end

local function IsRightTriggerControl(control)
    -- OnControl 事件中的物理右扳机 ZR/RT 判定。
    -- Switch 实测模式按上传的按键映射表识别；保守模式仅识别 CONTROL_OPEN_INVENTORY，减少误触。
    return IsControlValueInNames(control, GetPresetControls("right_trigger"))
end

local function IsControllerBuildControl(control)
    return IsRightTriggerControl(control)
end


local function IsControllerCraftingMenuOpen(pc)
    local inst = pc ~= nil and pc.inst or nil
    local hud = inst ~= nil and inst.HUD or nil
    if hud == nil then
        return false
    end

    -- DST / Controller Switch 手柄 mod 都会用 HUD:IsCraftingOpen() 判断制作栏是否打开。
    if hud.IsCraftingOpen ~= nil then
        local ok, result = SafePCall(function()
            return hud:IsCraftingOpen()
        end)
        if ok and result == true then
            return true
        end
    end

    local controls = hud.controls
    local craftingmenu = controls ~= nil and controls.craftingmenu or nil
    if craftingmenu ~= nil and craftingmenu.IsCraftingOpen ~= nil then
        local ok, result = SafePCall(function()
            return craftingmenu:IsCraftingOpen()
        end)
        if ok and result == true then
            return true
        end
    end

    -- 兜底：部分 UI 只通过 shown/visible 标记表达打开状态。
    if craftingmenu ~= nil then
        if craftingmenu.shown == true or craftingmenu.focus == true then
            return true
        end
        if craftingmenu.IsVisible ~= nil then
            local ok, result = SafePCall(function()
                return craftingmenu:IsVisible()
            end)
            if ok and result == true then
                return true
            end
        end
    end

    return false
end

local function IsControllerAnnounceModifierPressed()
    -- 快捷宣告修饰键使用物理左肩键 L/LB。
    return IsActualLeftShoulderPressed()
end

local function IsControllerInspectControl(control)
    -- 环境宣告只接管预设中的检查键。
    -- 默认仍只使用 CONTROL_INSPECT，避免物品栏/菜单里的 X 键功能被误接管。
    return IsControlValueInNames(control, GetPresetControls("inspect"))
end

local function IsControllerDPadUpControl(control)
    return IsControlValueInNames(control, GetPresetControls("dpad_up"))
end

local function IsControllerMoveControl(control)
    return IsControlValueInNames(control, GetPresetControls("move"))
end

local function IsCurrentAnim(ent, ...)
    if ent == nil or ent.AnimState == nil then
        return false
    end

    local anims = {...}
    for _, anim in ipairs(anims) do
        if ent.AnimState:IsCurrentAnimation(anim) then
            return true
        end
    end

    return false
end


-- 左肩键+A：第一次显示阵列预览，第二次确认批量放置/种植
-- 右肩键 + 方向键上：切换阵列大小 2×2～8×8；圆形模式按“中心点算第1圈”解释
-- 左肩键+方向键上：切换阵列模式 方形、前方直线、圆形密铺
-- 右肩键+B：保留副动作/批量副动作，不用于取消或重置阵列设置
-- 双击 X：宣告环境中的检查目标；不再使用肩键+X 宣告
local CONTROLLER_DEPLOY_THREAD_ID = "aq_controller_compat_deploy_thread"
local CONTROLLER_CRAFT_THREAD_ID = "aq_controller_compat_craft_thread"
local CONTROLLER_CRAFT_COOLDOWN = 0.25
local CONTROLLER_DEPLOY_DOUBLE_TAP_TIME = 0.45
local CONTROLLER_DEPLOY_SETTING_COOLDOWN = 0.18
local CONTROLLER_CIRCLE_SPACING_SAFE_FACTOR = 1.05

local CONTROLLER_DEPLOY_SIZES = {2, 3, 4, 5, 6, 7, 8}
local CONTROLLER_DEPLOY_MODES =
{
    {key = "square", label = "方形"},
    {key = "frontline", label = "直线"},
    {key = "circle_triangular", label = "圆形密铺"},
}

local controller_deploy_size_index = 1
local controller_deploy_mode_index = 1
local controller_deploy_last_tap_time = 0
local controller_deploy_last_tap_prefab = nil
local controller_deploy_last_setting_time = 0
local controller_craft_last_time = 0
local controller_craft_last_recipe = nil
local controller_craft_last_skin = nil
local controller_craft_last_skin_by_recipe = {}
local controller_announce_last_time = 0
local controller_announce_last_tap_time = 0
local controller_announce_last_tap_prefab = nil
local controller_announce_last_input_time = 0
local controller_dpad_up_last_time = 0

local CONTROLLER_DEPLOY_PREVIEW_MAX_MARKERS = 180
local CONTROLLER_DEPLOY_PREVIEW_PREFABS = {"reticuleaoe", "reticuleaoeping"}
local controller_deploy_preview =
{
    markers = {},
    plan = nil,
}
local RefreshControllerDeployPreview

local CONTROLLER_ANNOUNCE_COOLDOWN = 0.5
local CONTROLLER_ANNOUNCE_DOUBLE_TAP_TIME = 0.45
local CONTROLLER_ANNOUNCE_DUPLICATE_SUPPRESS_TIME = 0.08
local CONTROLLER_ANNOUNCE_RANGE = 15

local DEPLOY_SPACING_FALLBACKS =
{
    -- 仅作为兜底：优先使用游戏物品自身的 DeploySpacingRadius()。
    wall = 1,
    fence = 1,
    trap = 2,
    mine = 2,
    turf = 4,
    moonbutterfly = 4,
}

local function ItemHasTag(item, tag)
    return item ~= nil and item.HasTag ~= nil and item:HasTag(tag)
end

local function GetControllerDeploySize()
    return CONTROLLER_DEPLOY_SIZES[controller_deploy_size_index] or 2
end

local function GetControllerDeployMode()
    return CONTROLLER_DEPLOY_MODES[controller_deploy_mode_index] or CONTROLLER_DEPLOY_MODES[1]
end

local function GetControllerDeployText()
    local size = GetControllerDeploySize()
    local mode = GetControllerDeployMode()

    if mode ~= nil and mode.key == "circle_triangular" then
        return Text("deploy_text_circle", {size = size, mode = mode.label})
    end

    return Text("deploy_text_grid", {size = size, mode = mode ~= nil and mode.label or ""})
end

local function SayByPlayer(inst, text)
    if inst == nil or text == nil then
        return
    end

    if inst.components ~= nil and inst.components.talker ~= nil then
        inst.components.talker:Say(text)
        return
    end

    if inst.replica ~= nil and inst.replica.talker ~= nil and inst.replica.talker.Say ~= nil then
        inst.replica.talker:Say(text)
    end
end

-- 统一提示入口：用于“阶段/结果”提示，避免高频操作刷屏。
local controller_tip_last_time_by_key = {}

local function SayControllerTip(inst, key, text, min_interval)
    if inst == nil or text == nil then
        return
    end

    if key ~= nil then
        local now = G.GetTime ~= nil and G.GetTime() or 0
        local interval = min_interval or 0.8
        local last = controller_tip_last_time_by_key[key] or -999
        if now - last < interval then
            return
        end
        controller_tip_last_time_by_key[key] = now
    end

    SayByPlayer(inst, text)
end

local function CountTableValues(t)
    local count = 0
    if t ~= nil then
        for _ in pairs(t) do
            count = count + 1
        end
    end
    return count
end

local function GetActionDisplayText(act)
    if act == nil then
        return "动作"
    end

    if act.GetActionString ~= nil then
        local ok, result = SafePCall(function()
            return act:GetActionString()
        end)
        if ok and result ~= nil and tostring(result) ~= "" then
            return tostring(result)
        end
    end

    if act.action ~= nil then
        return tostring(act.action.id or act.action.str or act.action.code or "动作")
    end

    return "动作"
end

local function ShouldSayCountProgress(done, total)
    if done == nil or total == nil or total <= 0 then
        return false
    end

    if done <= 1 or done >= total then
        return true
    end

    if total <= 15 then
        return true
    elseif total <= 50 then
        return done % 5 == 0
    end

    return done % 10 == 0
end

local function FormatActionQueueProgress(aq, fallback_rightclick, state_text)
    local info = aq ~= nil and aq._controller_action_queue_info or nil
    if info ~= nil then
        local prefix = info.prefix or (fallback_rightclick and "批量副动作" or "批量主动作")
        local action_text = info.action_text or "动作"
        local done = info.done or 0
        local total = info.total or 0
        local state = state_text ~= nil and tostring(state_text) or "执行中"
        return Text("action_progress", {prefix = prefix, action = action_text, state = state, done = done, total = total})
    end

    return Text(fallback_rightclick and "action_queue_running_alt" or "action_queue_running_main")
end

local function SayActionQueueProgress(aq, force, state_text)
    local info = aq ~= nil and aq._controller_action_queue_info or nil
    if info == nil or aq.inst == nil then
        return
    end

    local done = info.done or 0
    local total = info.total or 0
    if not force and not ShouldSayCountProgress(done, total) then
        return
    end

    local text = FormatActionQueueProgress(aq, info.rightclick, state_text or "执行中")
    SayControllerTip(aq.inst, "action_queue_progress", text, force and 0 or 0.25)
end

local function AdvanceActionQueueProgress(aq)
    local info = aq ~= nil and aq._controller_action_queue_info or nil
    if info == nil then
        return
    end

    info.done = math.min((info.done or 0) + 1, info.total or 0)

    if info.total ~= nil and info.total > 0 and info.done >= info.total then
        if not info.finished_said then
            info.finished_said = true
            SayActionQueueProgress(aq, true, "完成")
        end
    else
        SayActionQueueProgress(aq, false, "执行中")
    end
end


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

-- Controller auto cooking: reuses the same client-side approach as Auto Cooking,
-- but is scoped to this mod's controller shortcut and cancellation flow.
G.AQ_CONTROLLER_AUTO_COOKING = (function()
local CONTROLLER_AUTO_COOKING_THREAD_ID = "aq_controller_compat_auto_cooking_thread"
local CONTROLLER_AUTO_COOKING_RANGE = 25
local CONTROLLER_AUTO_COOKING_AUTO_CLOSE_RANGE = 4
local CONTROLLER_AUTO_COOKING_MAX_HARVEST_DIST = 64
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
end)()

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

local function SayControllerDeploySetting(inst)
    SayByPlayer(inst, Text("setting_summary", {text = GetControllerDeployText()}))
end

local function ShiftDeploySize(pc, step)
    local now = G.GetTime ~= nil and G.GetTime() or 0
    if now - controller_deploy_last_setting_time < CONTROLLER_DEPLOY_SETTING_COOLDOWN then
        return true
    end
    controller_deploy_last_setting_time = now

    local count = #CONTROLLER_DEPLOY_SIZES
    controller_deploy_size_index = controller_deploy_size_index + step

    if controller_deploy_size_index < 1 then
        controller_deploy_size_index = count
    elseif controller_deploy_size_index > count then
        controller_deploy_size_index = 1
    end

    SayControllerDeploySetting(pc ~= nil and pc.inst or nil)
    if controller_deploy_preview ~= nil and controller_deploy_preview.plan ~= nil and RefreshControllerDeployPreview ~= nil then
        RefreshControllerDeployPreview(pc, true)
    end
    return true
end

local function ShiftDeployMode(pc, step)
    local now = G.GetTime ~= nil and G.GetTime() or 0
    if now - controller_deploy_last_setting_time < CONTROLLER_DEPLOY_SETTING_COOLDOWN then
        return true
    end
    controller_deploy_last_setting_time = now

    local count = #CONTROLLER_DEPLOY_MODES
    controller_deploy_mode_index = controller_deploy_mode_index + step

    if controller_deploy_mode_index < 1 then
        controller_deploy_mode_index = count
    elseif controller_deploy_mode_index > count then
        controller_deploy_mode_index = 1
    end

    SayControllerDeploySetting(pc ~= nil and pc.inst or nil)
    if controller_deploy_preview ~= nil and controller_deploy_preview.plan ~= nil and RefreshControllerDeployPreview ~= nil then
        RefreshControllerDeployPreview(pc, true)
    end
    return true
end

local function GetActiveItemFromController(pc, aq)
    local inv = pc ~= nil and pc.inst ~= nil and pc.inst.replica ~= nil and pc.inst.replica.inventory or nil
    if inv ~= nil and inv.GetActiveItem ~= nil then
        local active_item = inv:GetActiveItem()
        if active_item ~= nil then
            return active_item
        end
    end

    if aq ~= nil and aq.GetActiveItem ~= nil then
        return aq:GetActiveItem()
    end

    return nil
end

local function GetControllerDeploySpacing(item)
    if item == nil then
        return 1
    end

    -- 优先读取游戏自身的部署间距；普通草根、树苗、浆果丛等不再靠手写表判断。
    local inventoryitem = item.replica ~= nil and item.replica.inventoryitem or nil
    if inventoryitem ~= nil and inventoryitem.DeploySpacingRadius ~= nil then
        local spacing = inventoryitem:DeploySpacingRadius()
        if spacing ~= nil and spacing ~= 0 then
            return spacing
        end
    end

    -- 只有游戏没有返回有效间距时，才使用 ActionQueue 原本少量特殊兜底规则。
    for key, spacing in pairs(DEPLOY_SPACING_FALLBACKS) do
        local stringlib = SafeRawGet(G, "string")
        local prefab_match = item.prefab ~= nil
            and stringlib ~= nil
            and stringlib.find(item.prefab, key, 1, true) ~= nil

        if prefab_match or ItemHasTag(item, key) then
            return spacing
        end
    end

    return 1
end

local function IsDeployableActiveItem(item, inst)
    local inventoryitem = item ~= nil and item.replica ~= nil and item.replica.inventoryitem or nil
    return inventoryitem ~= nil
        and inventoryitem.IsDeployable ~= nil
        and inventoryitem:IsDeployable(inst)
end

local function IsFertilizerActiveItem(item)
    return ItemHasTag(item, "fertilizer")
end

local function GetPositionFromPlacer(placer)
    if placer ~= nil and placer.Transform ~= nil and placer.IsValid ~= nil and placer:IsValid() then
        return placer:GetPosition()
    end

    return nil
end

local function GetControllerFacingVectors(inst)
    local mathlib = SafeRawGet(G, "math")
    if inst == nil or inst.Transform == nil or mathlib == nil then
        return nil, nil
    end

    local degrees = SafeRawGet(G, "DEGREES") or 0.017453292519943

    -- 与手柄 mod 的 playercontroller 目标方向算法保持一致：
    -- heading_angle = -inst.Transform:GetRotation()
    -- dirx = math.cos(heading_angle * DEGREES)
    -- dirz = math.sin(heading_angle * DEGREES)
    -- 之前使用 sin(rotation), cos(rotation) 会让“前方直线”偏转约 90°，
    -- 表现为种植直线总出现在角色朝向的左手边。
    local heading_angle = -inst.Transform:GetRotation() * degrees
    local forward = G.Point(mathlib.cos(heading_angle), 0, mathlib.sin(heading_angle))

    -- 右方向只作为备用向量保留；前方直线实际会在 GetCardinalFacingVectors 中吸附到正方向。
    local right = G.Point(-forward.z, 0, forward.x)

    return forward, right
end

local function GetWorldGridVectors()
    -- 方形、横排、竖排固定使用世界坐标网格，避免随角色朝向旋转后出现“歪阵列”。
    return G.Point(0, 0, 1), G.Point(1, 0, 0)
end

local function GetCardinalFacingVectors(inst)
    -- 前方直线仍然参考角色朝向，但吸附到东/西/南/北四个正方向，避免斜线放置。
    local mathlib = SafeRawGet(G, "math")
    local forward = GetControllerFacingVectors(inst)
    if forward == nil or mathlib == nil then
        return GetWorldGridVectors()
    end

    if mathlib.abs(forward.x) >= mathlib.abs(forward.z) then
        local sx = forward.x >= 0 and 1 or -1
        return G.Point(sx, 0, 0), G.Point(0, 0, -sx)
    end

    local sz = forward.z >= 0 and 1 or -1
    return G.Point(0, 0, sz), G.Point(sz, 0, 0)
end

local function GetControllerDeployCenter(pc, spacing)
    if pc == nil or pc.inst == nil then
        return nil
    end

    -- 优先使用手柄放置预览点，这样不需要鼠标，也更符合当前手柄瞄准位置
    local center = GetPositionFromPlacer(pc.deployplacer)
        or GetPositionFromPlacer(pc.placer)
        or GetPositionFromPlacer(pc.fake_deployplacer)
        or GetPositionFromPlacer(pc.fake_placer)

    if center ~= nil then
        return center
    end

    -- 兜底：没有 placer 时，以玩家面前一段距离作为中心点
    if pc.inst.Transform == nil or pc.inst.GetPosition == nil then
        return nil
    end

    local player_pos = pc.inst:GetPosition()
    local dist = spacing * 2
    if dist < 2 then
        dist = 2
    end

    local forward = GetControllerFacingVectors(pc.inst)
    if forward == nil then
        return nil
    end

    return G.Point(
        player_pos.x + forward.x * dist,
        0,
        player_pos.z + forward.z * dist
    )
end

local function SnapDeployPoint(pos, item)
    if pos == nil then
        return nil
    end

    local x, y, z = pos:Get()

    -- 地皮类物品按地块中心部署
    if ItemHasTag(item, "groundtile") and G.TheWorld ~= nil and G.TheWorld.Map ~= nil then
        local tx, ty, tz = G.TheWorld.Map:GetTileCenterPoint(x, 0, z)
        return G.Point(tx, 0, tz)
    end

    -- 墙、栅栏类物品按 0.5 网格对齐，尽量贴合原 ActionQueue 的处理
    if ItemHasTag(item, "wallbuilder") or ItemHasTag(item, "fencebuilder") then
        local mathlib = SafeRawGet(G, "math")
        if mathlib ~= nil then
            return G.Point(mathlib.floor(x) + 0.5, 0, mathlib.floor(z) + 0.5)
        end
    end

    return G.Point(x, y, z)
end

local function MakeOffsetDeployPoint(center, forward, right, right_offset, forward_offset, item)
    return SnapDeployPoint(G.Point(
        center.x + right.x * right_offset + forward.x * forward_offset,
        0,
        center.z + right.z * right_offset + forward.z * forward_offset
    ), item)
end

local function GetTileCenterFromPosition(pos)
    if pos == nil or G.TheWorld == nil or G.TheWorld.Map == nil or G.TheWorld.Map.GetTileCenterPoint == nil then
        return nil
    end

    local x, y, z = pos:Get()
    local tx, ty, tz = G.TheWorld.Map:GetTileCenterPoint(x, 0, z)
    return G.Point(tx, 0, tz)
end

local function GetPlayerTileCenter(inst)
    if inst == nil or inst.GetPosition == nil then
        return nil
    end

    return GetTileCenterFromPosition(inst:GetPosition())
end

local function MakeTriangleCircleDeployPositionData(center, ring, spacing, item)
    local positions = {}
    if center == nil or ring == nil or ring < 0 or spacing == nil then
        return positions
    end

    local mathlib = SafeRawGet(G, "math")
    if mathlib == nil then
        return positions
    end

    local sqrt3 = mathlib.sqrt(3)
    local index = 1

    -- 三角晶格圆形筛选：i² + i*j + j² <= ring²。
    -- 注意：这里的 ring 是三角晶格半径。外层 UI 的“圈数”已在 BuildControllerDeployPlan 中换算为 size - 1，
    -- 即 UI 第1圈=中心点，UI 第2圈=中心点+外围第1圈。
    -- 这里不能只遍历 [-ring, ring]，否则会漏掉 i 或 j 超出 ring、但仍满足圆形边界条件的点。
    local limit = mathlib.ceil(2 * ring / sqrt3) + 1
    for i = -limit, limit do
        for j = -limit, limit do
            local grid_dist_sq = i * i + i * j + j * j
            if grid_dist_sq <= ring * ring then
                local x = center.x + spacing * (i + j * 0.5)
                local z = center.z + spacing * (j * sqrt3 * 0.5)
                local pos = SnapDeployPoint(G.Point(x, 0, z), item)

                if pos ~= nil then
                    positions[index] = {pos = pos, dist_sq = grid_dist_sq}
                    index = index + 1
                end
            end
        end
    end

    return positions
end

local function GetPointDistSq(a, b)
    if a == nil or b == nil then
        return 999999999
    end

    local dx = (a.x or 0) - (b.x or 0)
    local dz = (a.z or 0) - (b.z or 0)
    return dx * dx + dz * dz
end

local function PickNearestPositionData(list, current)
    local best_index = nil
    local best_dist = nil

    for i, data in ipairs(list) do
        if data ~= nil and data.pos ~= nil then
            local dist = GetPointDistSq(current, data.pos)
            if best_dist == nil
                or dist < best_dist
                or (dist == best_dist and (data.pos.z < list[best_index].pos.z
                    or (data.pos.z == list[best_index].pos.z and data.pos.x < list[best_index].pos.x))) then

                best_dist = dist
                best_index = i
            end
        end
    end

    return best_index
end

local function ReversePositionSegment(list, first, last)
    while first < last do
        list[first], list[last] = list[last], list[first]
        first = first + 1
        last = last - 1
    end
end

local function TwoOptPositionPath(path, max_passes)
    if #path <= 4 then
        return path
    end

    local epsilon = 0.000001
    local passes = max_passes or 3

    -- path[1] 是“路径起点锚点”（地皮中心，只用于算路，不部署）；
    -- path[#path] 是最后部署的中心点。二者固定，只优化中间部署顺序。
    for pass = 1, passes do
        local improved = false
        local n = #path

        for i = 2, n - 2 do
            for k = i + 1, n - 1 do
                local before = GetPointDistSq(path[i - 1], path[i]) + GetPointDistSq(path[k], path[k + 1])
                local after = GetPointDistSq(path[i - 1], path[k]) + GetPointDistSq(path[i], path[k + 1])

                if after + epsilon < before then
                    ReversePositionSegment(path, i, k)
                    improved = true
                end
            end
        end

        if not improved then
            break
        end
    end

    return path
end

local function SortPlainPositionsByNearestPath(positions, start_pos)
    local sorted = {}
    if not TableHasAnyValue(positions) then
        return sorted
    end

    local remaining = {}
    for _, pos in ipairs(positions) do
        if pos ~= nil then
            remaining[#remaining + 1] = pos
        end
    end

    local current = start_pos or remaining[1]

    while TableHasAnyValue(remaining) do
        local best_index = nil
        local best_dist = nil

        for i, pos in ipairs(remaining) do
            local d = GetPointDistSq(current, pos)
            if best_dist == nil
                or d < best_dist
                or (d == best_dist and best_index ~= nil and (pos.z < remaining[best_index].z
                    or (pos.z == remaining[best_index].z and pos.x < remaining[best_index].x))) then

                best_dist = d
                best_index = i
            end
        end

        if best_index == nil then
            break
        end

        local pos = remaining[best_index]
        sorted[#sorted + 1] = pos
        current = pos
        remaining[best_index] = remaining[#remaining]
        remaining[#remaining] = nil
    end

    return sorted
end

local function SortCirclePositionsShortestPath(position_data, center)
    local sorted = {}
    if not TableHasAnyValue(position_data) or center == nil then
        return sorted
    end

    local remaining = {}
    local center_pos = nil
    local max_dist_sq = 0

    for _, data in ipairs(position_data) do
        if data ~= nil and data.pos ~= nil then
            if data.dist_sq == 0 and center_pos == nil then
                center_pos = data.pos
            else
                remaining[#remaining + 1] = data
                if data.dist_sq ~= nil and data.dist_sq > max_dist_sq then
                    max_dist_sq = data.dist_sq
                end
            end
        end
    end

    if center_pos == nil then
        center_pos = center
    end

    -- 起点选在最外圈边缘，避免从中心开始部署导致玩家碰撞影响中心点。
    -- 若多个最外圈点到中心距离相同，用 z/x 固定顺序保证每次路径稳定。
    local start_index = nil
    local start_dist = nil
    for i, data in ipairs(remaining) do
        if data.dist_sq == max_dist_sq then
            local d = GetPointDistSq(center, data.pos)
            if start_dist == nil
                or d < start_dist
                or (d == start_dist and (data.pos.z < remaining[start_index].pos.z
                    or (data.pos.z == remaining[start_index].pos.z and data.pos.x < remaining[start_index].pos.x))) then

                start_dist = d
                start_index = i
            end
        end
    end

    local greedy = {}
    local current = center

    if start_index ~= nil then
        local start_data = remaining[start_index]
        greedy[#greedy + 1] = start_data.pos
        current = start_data.pos
        remaining[start_index] = remaining[#remaining]
        remaining[#remaining] = nil
    end

    -- 最近邻生成初始路径；距离相同时优先取更外侧点，减少过早钻回中心。
    while TableHasAnyValue(remaining) do
        local best_index = nil
        local best_dist = nil
        local best_grid_dist = nil

        for i, data in ipairs(remaining) do
            local d = GetPointDistSq(current, data.pos)
            local gd = data.dist_sq or 0

            if best_dist == nil
                or d < best_dist
                or (d == best_dist and gd > best_grid_dist)
                or (d == best_dist and gd == best_grid_dist and (data.pos.z < remaining[best_index].pos.z
                    or (data.pos.z == remaining[best_index].pos.z and data.pos.x < remaining[best_index].pos.x))) then

                best_dist = d
                best_grid_dist = gd
                best_index = i
            end
        end

        if best_index == nil then
            break
        end

        local data = remaining[best_index]
        greedy[#greedy + 1] = data.pos
        current = data.pos
        remaining[best_index] = remaining[#remaining]
        remaining[#remaining] = nil
    end

    -- 用 2-opt 对最近邻路径做局部优化：固定“地皮中心起点锚点”和“中心点最后部署”。
    local path = {center}
    for _, pos in ipairs(greedy) do
        path[#path + 1] = pos
    end
    path[#path + 1] = center_pos

    TwoOptPositionPath(path, 3)

    -- 去掉起点锚点，只返回真正要部署的点位；中心点仍保留在最后。
    for i = 2, #path do
        sorted[#sorted + 1] = path[i]
    end

    return sorted
end

local function WalkToDeployCenter(aq, inst, center)
    if aq == nil or aq.SendActionAndWait == nil or inst == nil or center == nil then
        return false
    end

    if G.BufferedAction == nil or G.ACTIONS == nil or G.ACTIONS.WALKTO == nil then
        return false
    end

    local act = G.BufferedAction(inst, nil, G.ACTIONS.WALKTO, nil, center)
    aq:SendActionAndWait(act, false)
    return true
end

local function CanDeployControllerItemAt(aq, inst, pos, item, no_snap)
    if aq == nil or pos == nil or item == nil then
        return false, true
    end

    local active_item = nil
    if aq.GetActiveItem ~= nil then
        active_item = aq:GetActiveItem()
    end

    if active_item == nil and aq.GetNewActiveItem ~= nil and item.prefab ~= nil then
        active_item = aq:GetNewActiveItem(item.prefab)
    end

    if active_item == nil then
        return false, true
    end

    local inventoryitem = active_item.replica ~= nil and active_item.replica.inventoryitem or nil
    if inventoryitem ~= nil and inventoryitem.CanDeploy ~= nil then
        local can_deploy
        if no_snap then
            can_deploy = WithGeometricSnapBypassed(function()
                return inventoryitem:CanDeploy(pos, nil, inst)
            end)
        else
            can_deploy = inventoryitem:CanDeploy(pos, nil, inst)
        end

        if can_deploy then
            return true, false
        end
    end

    return false, false
end


local function IsControllerBatchPlantingItem(item)
    if item == nil then
        return false
    end

    -- 只把“种植类部署物”切到圆形批量种植专用流程；墙、地皮、陷阱等保持原逻辑。
    if ItemHasTag(item, "groundtile")
        or ItemHasTag(item, "wallbuilder")
        or ItemHasTag(item, "fencebuilder")
        or ItemHasTag(item, "trap")
        or ItemHasTag(item, "mine") then

        return false
    end

    if ItemHasTag(item, "deployedfarmplant")
        or ItemHasTag(item, "deployedplant")
        or ItemHasTag(item, "plantable")
        or ItemHasTag(item, "treeseed") then

        return true
    end

    local prefab = item.prefab
    local stringlib = SafeRawGet(G, "string") or string
    if type(prefab) ~= "string" or stringlib == nil or stringlib.find == nil then
        return false
    end

    return prefab == "seeds"
        or stringlib.find(prefab, "dug_", 1, true) == 1
        or stringlib.find(prefab, "seed", 1, true) ~= nil
        or stringlib.find(prefab, "pinecone", 1, true) ~= nil
        or stringlib.find(prefab, "acorn", 1, true) ~= nil
        or stringlib.find(prefab, "twiggy_nut", 1, true) ~= nil
end

local function DeployControllerItemNoSnap(aq, inst, pos, item)
    if aq == nil or inst == nil or pos == nil or item == nil then
        return false
    end

    -- 这里必须从取物品、CanDeploy 到 SendAction 全过程都处于几何吸附绕过状态。
    -- 上一版在 TryDeployControllerItemAt 中先绕过 CanDeploy，但这里又普通 CanDeploy 一次，
    -- 会导致只有少数刚好落在几何网格上的点能通过，因此出现“只种两三个点”的现象。
    return WithGeometricSnapBypassed(function()
        local active_item = nil
        if aq.GetActiveItem ~= nil then
            active_item = aq:GetActiveItem()
        end

        if active_item == nil and aq.GetNewActiveItem ~= nil and item.prefab ~= nil then
            active_item = aq:GetNewActiveItem(item.prefab)
        end

        if active_item == nil then
            return false
        end

        local inventoryitem = active_item.replica ~= nil and active_item.replica.inventoryitem or nil
        if inventoryitem == nil or inventoryitem.CanDeploy == nil or not inventoryitem:CanDeploy(pos, nil, inst) then
            return false
        end

        if G.BufferedAction == nil or G.ACTIONS == nil or G.ACTIONS.DEPLOY == nil then
            return false
        end

        local act = G.BufferedAction(inst, nil, G.ACTIONS.DEPLOY, active_item, pos)
        local playercontroller = inst.components ~= nil and inst.components.playercontroller or nil
        if playercontroller ~= nil and playercontroller.deployplacer ~= nil and playercontroller.deployplacer.Transform ~= nil then
            act.rotation = playercontroller.deployplacer.Transform:GetRotation()
        end

        -- 使用 LeftClick RPC 直接把 DEPLOY 发到指定坐标。
        aq:SendActionAndWait(act, false)
        return true
    end)
end

local function TryDeployControllerItemAt(aq, inst, pos, item, no_snap)
    local can_deploy, no_item = CanDeployControllerItemAt(aq, inst, pos, item, no_snap)
    if no_item then
        return false, true
    end

    if not can_deploy then
        return false, false
    end

    if no_snap then
        if not DeployControllerItemNoSnap(aq, inst, pos, item) then
            return false, true
        end
    elseif not aq:DeployActiveItem(pos, item) then
        return false, true
    end

    if G.Sleep ~= nil then
        G.Sleep(aq.action_delay or 0.1)
    end

    return true, false
end

local function MakeControllerDeployPositions(center, spacing, item, pc)
    local positions = {}
    if center == nil then
        return positions
    end

    local size = GetControllerDeploySize()
    local mode = GetControllerDeployMode().key
    local inst = pc ~= nil and pc.inst or nil
    local forward, right

    if mode == "frontline" then
        forward, right = GetCardinalFacingVectors(inst)
    else
        forward, right = GetWorldGridVectors()
    end

    if forward == nil or right == nil then
        return positions
    end

    local index = 1

    if mode == "square" then
        for row = 1, size do
            local forward_offset = (row - (size + 1) / 2) * spacing

            -- 蛇形顺序，减少角色来回跑动
            if row % 2 == 1 then
                for col = 1, size do
                    local right_offset = (col - (size + 1) / 2) * spacing
                    positions[index] = MakeOffsetDeployPoint(center, forward, right, right_offset, forward_offset, item)
                    index = index + 1
                end
            else
                for col = size, 1, -1 do
                    local right_offset = (col - (size + 1) / 2) * spacing
                    positions[index] = MakeOffsetDeployPoint(center, forward, right, right_offset, forward_offset, item)
                    index = index + 1
                end
            end
        end
    elseif mode == "row" then
        for col = 1, size do
            local right_offset = (col - (size + 1) / 2) * spacing
            positions[index] = MakeOffsetDeployPoint(center, forward, right, right_offset, 0, item)
            index = index + 1
        end
    elseif mode == "column" then
        for row = 1, size do
            local forward_offset = (row - (size + 1) / 2) * spacing
            positions[index] = MakeOffsetDeployPoint(center, forward, right, 0, forward_offset, item)
            index = index + 1
        end
    elseif mode == "frontline" then
        for row = 1, size do
            local forward_offset = (row - 1) * spacing
            positions[index] = MakeOffsetDeployPoint(center, forward, right, 0, forward_offset, item)
            index = index + 1
        end
    end


    return positions
end

local function BuildControllerDeployPlan(pc, active_item)
    if pc == nil or pc.inst == nil or active_item == nil then
        return nil
    end

    local inst = pc.inst
    local mode_info = GetControllerDeployMode()
    local mode = mode_info ~= nil and mode_info.key or "square"
    local mode_label = mode_info ~= nil and mode_info.label or mode
    local circle_mode = mode == "circle_triangular"
    local batch_planting = circle_mode and IsControllerBatchPlantingItem(active_item)
    local raw_spacing = GetControllerDeploySpacing(active_item)
    local spacing = circle_mode and raw_spacing * CONTROLLER_CIRCLE_SPACING_SAFE_FACTOR or raw_spacing
    local center = batch_planting and GetControllerDeployCenter(pc, spacing)
        or (circle_mode and GetPlayerTileCenter(inst) or GetControllerDeployCenter(pc, spacing))

    if center == nil then
        return nil
    end

    local positions = nil
    if circle_mode then
        -- 圆形密铺的“圈数”改为从中心点算起：
        -- 2圈 = 中心点 + 外围第1圈；3圈 = 中心点 + 外围第1、2圈。
        -- 因此三角晶格实际半径要使用 size - 1，而不是原来的 size。
        local circle_layers = GetControllerDeploySize()
        local lattice_ring = math.max(circle_layers - 1, 0)
        local position_data = MakeTriangleCircleDeployPositionData(center, lattice_ring, spacing, active_item)
        positions = SortCirclePositionsShortestPath(position_data, center)
    else
        positions = MakeControllerDeployPositions(center, spacing, active_item, pc)
    end

    if not TableHasAnyValue(positions) then
        return nil
    end

    return
    {
        item_prefab = active_item.prefab,
        size = GetControllerDeploySize(),
        mode_key = mode,
        mode_label = mode_label,
        circle_mode = circle_mode,
        batch_planting = batch_planting,
        raw_spacing = raw_spacing,
        spacing = spacing,
        center = center,
        positions = positions,
        created_time = G.GetTime ~= nil and G.GetTime() or 0,
    }
end

local function RemoveControllerPreviewMarker(marker)
    if marker ~= nil and marker.IsValid ~= nil and marker:IsValid() and marker.Remove ~= nil then
        marker:Remove()
    end
end

local function ClearControllerDeployPreview(inst, silent)
    if controller_deploy_preview ~= nil and controller_deploy_preview.plan ~= nil and controller_deploy_preview.plan.positions ~= nil then
        for _, pos in ipairs(controller_deploy_preview.plan.positions) do
            if pos ~= nil then
                pos._aq_controller_preview_marker = nil
            end
        end
    end

    if controller_deploy_preview ~= nil and controller_deploy_preview.markers ~= nil then
        for _, marker in ipairs(controller_deploy_preview.markers) do
            RemoveControllerPreviewMarker(marker)
        end
    end

    controller_deploy_preview.markers = {}
    controller_deploy_preview.plan = nil
    controller_deploy_preview.executing = false

    if not silent then
        SayControllerTip(inst, "deploy_preview_clear", Text("deploy_preview_clear"), 0.5)
    end
end

local function StopControllerDeployPreviewAndRestore(pc, reason, silent)
    local inst = pc ~= nil and pc.inst or nil
    local aq = inst ~= nil and inst.components ~= nil and inst.components.actionqueuer or nil
    local had_preview = controller_deploy_preview ~= nil and controller_deploy_preview.plan ~= nil
    local had_geo = geometric_bypass_state ~= nil and (geometric_bypass_state.depth or 0) > 0

    if aq ~= nil and aq._controller_geometric_restore ~= nil then
        had_geo = true
    end

    if had_preview then
        ClearControllerDeployPreview(inst, true)
    end

    if aq ~= nil then
        RestoreControllerGeometricBypass(aq)
    else
        ForceRestoreGeometricSnapBypass()
    end

    if aq ~= nil and aq.action_thread ~= nil and aq.ClearActionThread ~= nil then
        aq:ClearActionThread()
    end

    ForceRestoreGeometricSnapBypass()

    if not silent and (had_preview or had_geo) then
        SayControllerTip(inst, "deploy_interrupt_cleanup", reason or Text("deploy_interrupt_cleanup"), 0.8)
    end

    return had_preview or had_geo
end

local function ClearControllerActionSelection(aq)
    if aq == nil then
        return false
    end

    local had_selection = TableHasAnyValue(aq.selected_ents)
    local old_suppress = aq._controller_suppress_progress_tip
    aq._controller_suppress_progress_tip = true

    if aq.ClearSelectedEntities ~= nil then
        aq:ClearSelectedEntities()
    elseif aq.selected_ents ~= nil then
        -- 兜底：如果行为学组件版本没有 ClearSelectedEntities，就手动取消 highlight。
        for ent in pairs(aq.selected_ents) do
            if ent ~= nil and ent.IsValid ~= nil and ent:IsValid() and ent.components ~= nil and ent.components.highlight ~= nil then
                ent.components.highlight:UnHighlight()
            end
            aq.selected_ents[ent] = nil
        end
    end

    aq._controller_suppress_progress_tip = old_suppress
    return had_selection
end

local function ForceStopControllerActionQueue(pc_or_aq, reason, silent)
    local aq = nil
    local inst = nil

    if pc_or_aq ~= nil and pc_or_aq.components ~= nil and pc_or_aq.components.actionqueuer ~= nil then
        inst = pc_or_aq
        aq = pc_or_aq.components.actionqueuer
    elseif pc_or_aq ~= nil and pc_or_aq.inst ~= nil and pc_or_aq.inst.components ~= nil and pc_or_aq.inst.components.actionqueuer ~= nil then
        inst = pc_or_aq.inst
        aq = pc_or_aq.inst.components.actionqueuer
    else
        aq = pc_or_aq
        inst = aq ~= nil and aq.inst or nil
    end

    if aq == nil then
        ForceRestoreGeometricSnapBypass()
        return false
    end

    local had_thread = aq.action_thread ~= nil
    local had_selection = TableHasAnyValue(aq.selected_ents)
    local had_preview = controller_deploy_preview ~= nil and controller_deploy_preview.plan ~= nil
    local had_geo = (geometric_bypass_state ~= nil and (geometric_bypass_state.depth or 0) > 0)
        or aq._controller_geometric_restore ~= nil
        or aq._controller_deploy_thread_active == true
    local action_info_for_stop = aq._controller_action_queue_info

    if not had_thread and not had_selection and not had_preview and not had_geo then
        return false
    end

    aq._controller_force_clear_selected_on_clear = true
    aq._controller_deploy_thread_active = false

    -- 立即清除可见残留：普通行为学高亮、阵列预览、几何吸附绕过状态。
    ClearControllerActionSelection(aq)
    if had_preview then
        ClearControllerDeployPreview(inst, true)
    end
    RestoreControllerGeometricBypass(aq)
    ForceRestoreGeometricSnapBypass()

    if had_thread and aq.ClearActionThread ~= nil then
        aq:ClearActionThread()
    end

    aq._controller_force_clear_selected_on_clear = nil

    if not silent then
        local info = action_info_for_stop
        local progress_text = info ~= nil and ("，进度=" .. tostring(info.done or 0) .. "/" .. tostring(info.total or 0)) or ""
        SayControllerTip(inst, "action_queue_force_stop", (reason or Text("action_cancel")) .. progress_text, 0.8)
    end

    return true
end

local function SpawnControllerPreviewMarker(pos, index, is_center)
    if pos == nil or G.CreateEntity == nil then
        return nil
    end

    -- 不再优先 SpawnPrefab("reticuleaoe"/"reticuleaoeping")。
    -- 这些 prefab 本身常带临时 FX 生命周期，容易出现“预览点闪一下就消失”。
    -- 这里直接创建本地持久标记，直到我们主动 Remove。
    local ok, marker = SafePCall(function()
        local ent = G.CreateEntity()
        ent.entity:AddTransform()
        ent.entity:AddAnimState()
        if ent.entity.SetCanSleep ~= nil then
            ent.entity:SetCanSleep(false)
        end
        ent:AddTag("FX")
        ent:AddTag("NOCLICK")
        ent:AddTag("DECOR")
        ent:AddTag("CLASSIFIED")
        ent.persists = false
        ent._aq_controller_preview_marker = true

        ent.AnimState:SetBank("reticuleaoe")
        ent.AnimState:SetBuild("reticuleaoe")
        ent.AnimState:PlayAnimation("idle", true)
        return ent
    end)

    if not ok or marker == nil then
        return nil
    end

    if marker.Transform ~= nil then
        marker.Transform:SetPosition(pos.x, 0.035, pos.z)
        if marker.Transform.SetScale ~= nil then
            local scale = is_center and 0.36 or 0.24
            marker.Transform:SetScale(scale, scale, scale)
        end
    end

    if marker.AnimState ~= nil then
        SafePCall(function()
            if marker.AnimState.SetLightOverride ~= nil then
                marker.AnimState:SetLightOverride(1)
            end
            if marker.AnimState.OverrideMultColour ~= nil then
                if is_center then
                    marker.AnimState:OverrideMultColour(1, 0.85, 0.20, 0.82)
                else
                    marker.AnimState:OverrideMultColour(0.05, 0.90, 1, 0.72)
                end
            end
            if marker.AnimState.SetAddColour ~= nil then
                if is_center then
                    marker.AnimState:SetAddColour(0.45, 0.28, 0.0, 0)
                else
                    marker.AnimState:SetAddColour(0.0, 0.22, 0.38, 0)
                end
            end
        end)
    end

    return marker
end

local function RemoveControllerPreviewMarkerForPos(pos)
    if pos ~= nil and pos._aq_controller_preview_marker ~= nil then
        RemoveControllerPreviewMarker(pos._aq_controller_preview_marker)
        pos._aq_controller_preview_marker = nil
    end
end

local function ShowControllerDeployPreview(pc, active_item, plan, refreshed)
    local inst = pc ~= nil and pc.inst or nil
    ClearControllerDeployPreview(inst, true)

    if plan == nil or not TableHasAnyValue(plan.positions) then
        SayControllerTip(inst, "deploy_preview_empty", Text("deploy_preview_empty"), 0.8)
        return false
    end

    controller_deploy_preview.plan = plan
    controller_deploy_preview.markers = {}

    local shown_count = 0
    local max_markers = CONTROLLER_DEPLOY_PREVIEW_MAX_MARKERS or 120
    local center_index = #plan.positions

    for i, pos in ipairs(plan.positions) do
        if i > max_markers then
            break
        end

        local marker = SpawnControllerPreviewMarker(pos, i, plan.circle_mode and i == center_index)
        if marker ~= nil then
            pos._aq_controller_preview_marker = marker
            controller_deploy_preview.markers[#controller_deploy_preview.markers + 1] = marker
            shown_count = shown_count + 1
        end
    end

    local msg = Text("deploy_preview_summary", {
        prefix = refreshed and "批量预览：已刷新 " or "批量预览：",
        mode = plan.mode_label,
        total = #plan.positions,
        circle = plan.circle_mode and "（中心算第1圈）" or "",
        shown = #plan.positions > max_markers and (" 显示=" .. tostring(shown_count)) or "",
    })

    SayByPlayer(inst, msg)
    return true
end

local function ControllerDeployPreviewMatches(active_item)
    local plan = controller_deploy_preview ~= nil and controller_deploy_preview.plan or nil
    if plan == nil or active_item == nil then
        return false
    end

    return plan.item_prefab == active_item.prefab
        and plan.size == GetControllerDeploySize()
        and plan.mode_key == (GetControllerDeployMode().key)
end

RefreshControllerDeployPreview = function(pc, refreshed)
    if controller_deploy_preview == nil or controller_deploy_preview.plan == nil then
        return false
    end

    local inst = pc ~= nil and pc.inst or nil
    local aq = inst ~= nil and inst.components ~= nil and inst.components.actionqueuer or nil
    local active_item = GetActiveItemFromController(pc, aq)

    if active_item == nil or not IsDeployableActiveItem(active_item, inst) then
        ClearControllerDeployPreview(inst, true)
        SayControllerTip(inst, "deploy_preview_cancel_item", Text("deploy_preview_cancel_item"), 0.8)
        return true
    end

    local plan = BuildControllerDeployPlan(pc, active_item)
    if plan == nil then
        ClearControllerDeployPreview(inst, true)
        SayControllerTip(inst, "deploy_preview_cancel_empty", Text("deploy_preview_cancel_empty"), 0.8)
        return true
    end

    return ShowControllerDeployPreview(pc, active_item, plan, refreshed)
end

local function TryTapControl(control, pc)
    if control == nil then
        return false
    end

    local ok_any = false

    -- 菜单界面中手柄 A 有时只经过 playercontroller:OnControl，
    -- 因此这里优先向当前 playercontroller 发送一次控制。
    local playercontroller = pc
    if playercontroller == nil and G.ThePlayer ~= nil and G.ThePlayer.components ~= nil then
        playercontroller = G.ThePlayer.components.playercontroller
    end
    if playercontroller ~= nil and type(playercontroller.OnControl) == "function" then
        local ok_down = SafePCall(function()
            playercontroller:OnControl(control, true)
        end)
        if G.Sleep ~= nil then
            G.Sleep(G.FRAMES or 0.033)
        end
        local ok_up = SafePCall(function()
            playercontroller:OnControl(control, false)
        end)
        ok_any = ok_any or (ok_down and ok_up)
    end

    if G.TheInput ~= nil and type(G.TheInput.OnControl) == "function" then
        local ok_down = SafePCall(function()
            G.TheInput:OnControl(control, true)
        end)
        if G.Sleep ~= nil then
            G.Sleep(G.FRAMES or 0.033)
        end
        local ok_up = SafePCall(function()
            G.TheInput:OnControl(control, false)
        end)
        ok_any = ok_any or (ok_down and ok_up)
    end

    if G.TheFrontEnd ~= nil and type(G.TheFrontEnd.OnControl) == "function" then
        local ok_down = SafePCall(function()
            G.TheFrontEnd:OnControl(control, true)
        end)
        if G.Sleep ~= nil then
            G.Sleep(G.FRAMES or 0.033)
        end
        local ok_up = SafePCall(function()
            G.TheFrontEnd:OnControl(control, false)
        end)
        ok_any = ok_any or (ok_down and ok_up)
    end

    local screen = G.TheFrontEnd ~= nil and G.TheFrontEnd.GetActiveScreen ~= nil and G.TheFrontEnd:GetActiveScreen() or nil
    if screen ~= nil and type(screen.OnControl) == "function" then
        local ok_down = SafePCall(function()
            screen:OnControl(control, true)
        end)
        if G.Sleep ~= nil then
            G.Sleep(G.FRAMES or 0.033)
        end
        local ok_up = SafePCall(function()
            screen:OnControl(control, false)
        end)
        ok_any = ok_any or (ok_down and ok_up)
    end

    return ok_any
end

local function SleepForGeometricMenu(seconds)
    if G.Sleep ~= nil then
        G.Sleep(seconds)
    end
end

local function TryTapKeyboardKeyInputOnly(key)
    -- 只把按键发给 TheInput，一次只走一个输入通道。
    -- v14 的问题是同一个 B 同时发给 TheInput / FrontEnd / ActiveScreen：
    -- B 先打开几何设置界面，随后又被新打开的界面收到，导致界面瞬间关闭。
    local input = G.TheInput
    if key == nil or input == nil then
        return false
    end

    if type(input.OnRawKey) == "function" then
        local ok_down = SafePCall(function()
            input:OnRawKey(key, true)
        end)
        SleepForGeometricMenu(G.FRAMES or 0.033)
        local ok_up = SafePCall(function()
            input:OnRawKey(key, false)
        end)

        if ok_down and ok_up then
            return true
        end
    end

    if type(input.OnKeyDown) == "function" then
        local ok_down = SafePCall(function()
            input:OnKeyDown(key)
        end)
        SleepForGeometricMenu(G.FRAMES or 0.033)
        local ok_up = true
        if type(input.OnKeyUp) == "function" then
            ok_up = SafePCall(function()
                input:OnKeyUp(key)
            end)
        end

        return ok_down and ok_up
    end

    return false
end

local function AddUniqueWidget(list, widget)
    if widget == nil then
        return
    end

    for _, existing in ipairs(list) do
        if existing == widget then
            return
        end
    end

    table.insert(list, widget)
end

local function GetGeometricMenuFocusWidgets()
    local widgets = {}
    local front_end = G.TheFrontEnd
    local screen = front_end ~= nil and front_end.GetActiveScreen ~= nil and front_end:GetActiveScreen() or nil

    if front_end ~= nil and type(front_end.GetFocusWidget) == "function" then
        local ok, widget = SafePCall(function()
            return front_end:GetFocusWidget()
        end)
        if ok then
            AddUniqueWidget(widgets, widget)
        end
    end

    if screen ~= nil then
        if type(screen.GetDeepestFocus) == "function" then
            local ok, widget = SafePCall(function()
                return screen:GetDeepestFocus()
            end)
            if ok then
                AddUniqueWidget(widgets, widget)
            end
        end

        if type(screen.GetFocus) == "function" then
            local ok, widget = SafePCall(function()
                return screen:GetFocus()
            end)
            if ok then
                AddUniqueWidget(widgets, widget)
            end
        end

        AddUniqueWidget(widgets, screen.focus)
        AddUniqueWidget(widgets, screen._focus)
        AddUniqueWidget(widgets, screen)
    end

    return widgets
end

local function TryTapMenuAcceptOnFocus(pc)
    -- 几何设置界面打开后，真正响应 Enter 的往往不是 Screen 本体，
    -- 而是当前焦点按钮。因此优先把“确认/接受”发送给焦点控件。
    local controls =
    {
        SafeRawGet(G, "CONTROL_ACCEPT"),
        SafeRawGet(G, "CONTROL_MENU_ACCEPT"),
        SafeRawGet(G, "CONTROL_CONTROLLER_ACTION"),
        SafeRawGet(G, "CONTROL_PRIMARY"),
    }

    for _, widget in ipairs(GetGeometricMenuFocusWidgets()) do
        if widget ~= nil and type(widget.OnControl) == "function" then
            for _, control in ipairs(controls) do
                if control ~= nil then
                    local ok_down = SafePCall(function()
                        widget:OnControl(control, true)
                    end)
                    SleepForGeometricMenu(0.08)
                    local ok_up = SafePCall(function()
                        widget:OnControl(control, false)
                    end)
                    if ok_down and ok_up then
                        return true
                    end
                end
            end
        end
    end

    -- 兜底：部分界面只通过 playercontroller/front-end 接收 ACCEPT 控制。
    for _, control in ipairs(controls) do
        if TryTapControl(control, pc) then
            return true
        end
    end

    return false
end

local function TryTapKeyboardEnterOnActiveScreen(pc)
    -- v15 中只把 Enter 发给 ActiveScreen；如果几何界面的按钮在焦点控件上，
    -- Screen 本体会收到函数调用但不会切换按钮。本版改为：
    -- 1) 优先向焦点按钮发送 ACCEPT；
    -- 2) 再向 TheInput 发送真实 Enter；
    -- 3) 最后再走 Screen/FrontEnd raw key 兜底。
    local key_enter = SafeRawGet(G, "KEY_ENTER") or SafeRawGet(G, "KEY_RETURN") or 13
    local screen = G.TheFrontEnd ~= nil and G.TheFrontEnd.GetActiveScreen ~= nil and G.TheFrontEnd:GetActiveScreen() or nil
    local ok_any = false

    if TryTapMenuAcceptOnFocus(pc) then
        return true
    end

    ok_any = TryTapKeyboardKeyInputOnly(key_enter) or ok_any
    SleepForGeometricMenu(0.12)

    if G.TheFrontEnd ~= nil and type(G.TheFrontEnd.OnRawKey) == "function" then
        local ok_down = SafePCall(function()
            G.TheFrontEnd:OnRawKey(key_enter, true)
        end)
        SleepForGeometricMenu(0.08)
        local ok_up = SafePCall(function()
            G.TheFrontEnd:OnRawKey(key_enter, false)
        end)
        ok_any = ok_any or (ok_down and ok_up)
    end

    if screen ~= nil and type(screen.OnRawKey) == "function" then
        local ok_down = SafePCall(function()
            screen:OnRawKey(key_enter, true)
        end)
        SleepForGeometricMenu(0.08)
        local ok_up = SafePCall(function()
            screen:OnRawKey(key_enter, false)
        end)
        ok_any = ok_any or (ok_down and ok_up)
    end

    if screen ~= nil and type(screen.OnKeyDown) == "function" then
        local ok_down = SafePCall(function()
            screen:OnKeyDown(key_enter)
        end)
        SleepForGeometricMenu(0.08)
        local ok_up = true
        if type(screen.OnKeyUp) == "function" then
            ok_up = SafePCall(function()
                screen:OnKeyUp(key_enter)
            end)
        end
        ok_any = ok_any or (ok_down and ok_up)
    end

    return ok_any
end


local function IsControllerDeployMoveInterrupted(pc)
    if pc == nil then
        return false
    end

    local controls =
    {
        SafeRawGet(G, "CONTROL_MOVE_UP"),
        SafeRawGet(G, "CONTROL_MOVE_DOWN"),
        SafeRawGet(G, "CONTROL_MOVE_LEFT"),
        SafeRawGet(G, "CONTROL_MOVE_RIGHT"),
    }

    if pc.IsAnyOfControlsPressed ~= nil then
        local valid = {}
        for _, control in ipairs(controls) do
            if control ~= nil then
                valid[#valid + 1] = control
            end
        end
        if #valid > 0 then
            local ok, pressed = SafePCall(function()
                return pc:IsAnyOfControlsPressed(unpack(valid))
            end)
            if ok and pressed then
                return true
            end
        end
    end

    local input = SafeRawGet(G, "TheInput")
    if input ~= nil and input.IsControlPressed ~= nil then
        for _, control in ipairs(controls) do
            if control ~= nil and input:IsControlPressed(control) then
                return true
            end
        end
    end

    return false
end

local function DoControllerDeploy(pc, active_item, deploy_plan)
    if not ENABLE_CONTROLLER_DEPLOY then
        return false
    end

    if pc == nil or pc.inst == nil then
        return false
    end

    local inst = pc.inst
    local aq = inst.components ~= nil and inst.components.actionqueuer or nil
    if aq == nil or aq.DeployActiveItem == nil or aq.ClearActionThread == nil then
        return false
    end

    if aq.action_thread ~= nil then
        return true
    end

    local plan = deploy_plan or BuildControllerDeployPlan(pc, active_item)
    if plan == nil or not TableHasAnyValue(plan.positions) then
        return false
    end

    local mode = plan.mode_key
    local circle_mode = plan.circle_mode
    local batch_planting = plan.batch_planting
    local spacing = plan.spacing
    local center = plan.center
    local positions = plan.positions

    local mode_label = plan.mode_label or mode
    if batch_planting then
        SayControllerTip(inst, "deploy_prepare_plant", Text("deploy_prepare_plant", {mode = mode_label, total = #positions}), 0.5)
    else
        SayControllerTip(inst, "deploy_prepare", Text("deploy_prepare", {mode = mode_label, total = #positions}), 0.5)
    end

    aq._controller_deploy_thread_active = true
    aq.action_thread = G.StartThread(function()
        if inst.ClearBufferedAction ~= nil then
            inst:ClearBufferedAction()
        end

        local restore_geometric_bypass = nil
        local deployed_count = 0
        local failed_count = 0
        local stop_reason = nil

        if batch_planting then
            SayByPlayer(inst, Text("plant_stage_prepare"))
            SayByPlayer(inst, Text("plant_stage_points", {total = #positions, spacing = spacing}))
            restore_geometric_bypass = BeginGeometricSnapBypass()
            aq._controller_geometric_restore = restore_geometric_bypass
            if restore_geometric_bypass ~= nil then
                SayByPlayer(inst, Text("plant_stage_geo_on"))
            elseif not ENABLE_GEOMETRIC_BYPASS then
                SayByPlayer(inst, Text("plant_stage_geo_disabled"))
            else
                SayByPlayer(inst, Text("plant_stage_geo_off"))
            end
        end

        if circle_mode then
            if batch_planting then
                SayByPlayer(inst, Text("plant_stage_walk_center"))
            end
            WalkToDeployCenter(aq, inst, center)
            if batch_planting then
                SayByPlayer(inst, Text("plant_stage_main_path"))
            end
        end

        local retry_positions = {}

        if not batch_planting then
            SayControllerTip(inst, "deploy_begin", Text("deploy_begin", {total = #positions}), 0.5)
        end

        for _, pos in ipairs(positions) do
            if inst == nil or not inst:IsValid() then
                stop_reason = "角色无效，队列停止"
                break
            end

            if IsControllerDeployMoveInterrupted(pc) then
                stop_reason = "移动打断，队列停止"
                break
            end

            local deployed, stop_queue = TryDeployControllerItemAt(aq, inst, pos, active_item, batch_planting)
            if stop_queue then
                stop_reason = "物品不足或动作失败，队列停止"
                break
            end

            if deployed then
                deployed_count = deployed_count + 1
                if ShouldSayCountProgress(deployed_count, #positions) then
                    SayControllerTip(inst, "deploy_count_progress", Text("deploy_progress", {prefix = batch_planting and "批量种植：" or "批量放置：", done = deployed_count, total = #positions}), 0.25)
                end
                RemoveControllerPreviewMarkerForPos(pos)
            elseif circle_mode then
                retry_positions[#retry_positions + 1] = pos
                failed_count = failed_count + 1
            else
                -- 普通方形/直线保持原逻辑：遇到不可部署点不额外重试。
            end
        end

        if batch_planting then
            SayByPlayer(inst, Text("plant_stage_main_done", {done = deployed_count, retry = #retry_positions}))
        end

        if circle_mode then
            -- 第一阶段：只重试第一轮明确失败的点位，解决玩家站位/网络延迟造成的临时失败。
            for retry = 1, 2 do
                if not TableHasAnyValue(retry_positions) then
                    break
                end

                if batch_planting then
                    SayByPlayer(inst, Text("plant_stage_retry", {round = retry, left = #retry_positions}))
                end

                if G.Sleep ~= nil then
                    G.Sleep((aq.action_delay or 0.1) * 2)
                end

                local next_retry_positions = {}
                local retry_order = SortPlainPositionsByNearestPath(retry_positions, inst:GetPosition())
                local retry_deployed_count = 0

                for _, pos in ipairs(retry_order) do
                    if inst == nil or not inst:IsValid() then
                        stop_reason = "角色无效，队列停止"
                        break
                    end

                    if IsControllerDeployMoveInterrupted(pc) then
                        stop_reason = "移动打断，队列停止"
                        break
                    end

                    local deployed, stop_queue = TryDeployControllerItemAt(aq, inst, pos, active_item, batch_planting)
                    if stop_queue then
                        next_retry_positions = {}
                        stop_reason = "物品不足或动作失败，队列停止"
                        break
                    end

                    if deployed then
                        deployed_count = deployed_count + 1
                        retry_deployed_count = retry_deployed_count + 1
                        if ShouldSayCountProgress(deployed_count, #positions) then
                            SayControllerTip(inst, "deploy_count_progress", Text("deploy_progress_retry", {done = deployed_count, total = #positions}), 0.25)
                        end
                        RemoveControllerPreviewMarkerForPos(pos)
                    else
                        next_retry_positions[#next_retry_positions + 1] = pos
                    end
                end

                retry_positions = next_retry_positions

                if batch_planting then
                    SayByPlayer(inst, Text("plant_stage_retry_done", {count = retry_deployed_count, left = #retry_positions}))
                end

                if stop_reason ~= nil then
                    break
                end
            end

            -- 第二阶段：全局补扫。
            -- 有障碍物时，某些点第一次不可种，附近点也可能因为路径/玩家站位被跳过。
            -- 主路径和重试结束后，再扫描全部原始点位；只要此刻 CanDeploy 为 true，就补种。
            local sweep_deployed_count = 0
            if stop_reason == nil then
                for sweep = 1, 2 do
                    if inst == nil or not inst:IsValid() then
                        stop_reason = "角色无效，队列停止"
                        break
                    end

                    if batch_planting then
                        SayByPlayer(inst, Text("plant_stage_sweep", {round = sweep}))
                    end

                    if G.Sleep ~= nil then
                        G.Sleep((aq.action_delay or 0.1) * 2)
                    end

                    local sweep_order = SortPlainPositionsByNearestPath(positions, inst:GetPosition())
                    local any_deployed = false
                    local sweep_round_count = 0

                    for _, pos in ipairs(sweep_order) do
                        if inst == nil or not inst:IsValid() then
                            stop_reason = "角色无效，队列停止"
                            break
                        end

                        if IsControllerDeployMoveInterrupted(pc) then
                            stop_reason = "移动打断，队列停止"
                            break
                        end

                        local can_deploy, no_item = CanDeployControllerItemAt(aq, inst, pos, active_item, batch_planting)
                        if no_item then
                            any_deployed = false
                            stop_reason = "物品不足，补扫停止"
                            break
                        end

                        if can_deploy then
                            local deployed, stop_queue = TryDeployControllerItemAt(aq, inst, pos, active_item, batch_planting)
                            if stop_queue then
                                any_deployed = false
                                stop_reason = "动作失败，补扫停止"
                                break
                            end

                            if deployed then
                                any_deployed = true
                                deployed_count = deployed_count + 1
                                sweep_deployed_count = sweep_deployed_count + 1
                                sweep_round_count = sweep_round_count + 1
                                if ShouldSayCountProgress(deployed_count, #positions) then
                                    SayControllerTip(inst, "deploy_count_progress", Text("deploy_progress_sweep", {done = deployed_count, total = #positions}), 0.25)
                                end
                                RemoveControllerPreviewMarkerForPos(pos)
                            end
                        end
                    end

                    if batch_planting then
                        SayByPlayer(inst, Text("plant_stage_sweep_done", {count = sweep_round_count}))
                    end

                    if stop_reason ~= nil or not any_deployed then
                        break
                    end
                end
            end

            if sweep_deployed_count > 0 then
                SayByPlayer(inst, Text("plant_stage_sweep_total", {count = sweep_deployed_count}))
            elseif TableHasAnyValue(retry_positions) then
                -- 这里的剩余未种通常是真正被障碍物/地形/已占用物挡住的点。
                SayByPlayer(inst, Text("plant_stage_left", {left = #retry_positions}))
            end
        end

        if batch_planting then
            if restore_geometric_bypass ~= nil then
                RestoreControllerGeometricBypass(aq)
                restore_geometric_bypass = nil
                SayByPlayer(inst, Text("plant_stage_geo_restored"))
            end

            if stop_reason ~= nil then
                SayByPlayer(inst, Text("deploy_stop_plant", {reason = stop_reason}))
            else
                SayByPlayer(inst, Text("deploy_done_plant", {sent = deployed_count}))
            end
        else
            if stop_reason ~= nil then
                SayByPlayer(inst, Text("deploy_stop_place", {reason = stop_reason}))
            else
                SayByPlayer(inst, Text("deploy_done_place", {sent = deployed_count, skipped = failed_count}))
            end
        end

        ClearControllerDeployPreview(inst, true)
        RestoreControllerGeometricBypass(aq)
        ForceRestoreGeometricSnapBypass()
        aq._controller_deploy_thread_active = false
        aq:ClearActionThread()
    end, CONTROLLER_DEPLOY_THREAD_ID)

    return true
end

local function TryControllerDeploy(pc)
    if not ENABLE_CONTROLLER_DEPLOY then
        return false
    end

    if pc == nil or pc.inst == nil then
        return false
    end

    if not IsActualLeftShoulderPressed() then
        return false
    end

    -- AOE/技能瞄准时不接管，避免影响战斗和技能释放
    if pc.IsAOETargeting ~= nil and pc:IsAOETargeting() then
        return false
    end

    local inst = pc.inst
    local aq = inst.components ~= nil and inst.components.actionqueuer or nil
    if aq == nil then
        return false
    end

    -- 已有行为队列执行时，吞掉左肩键+A，避免重复启动部署线程
    if aq.action_thread ~= nil then
        SayControllerTip(inst, "deploy_queue_busy", Text("deploy_queue_busy"), 1.0)
        return true
    end

    local active_item = GetActiveItemFromController(pc, aq)
    if active_item == nil or not IsDeployableActiveItem(active_item, inst) then
        if controller_deploy_preview ~= nil and controller_deploy_preview.plan ~= nil then
            ClearControllerDeployPreview(inst, true)
        end
        return false
    end

    -- 第一次左肩键+A显示预览；第二次左肩键+A确认执行。
    -- 不再要求 0.45 秒内双击，这样可以先观察点位再决定是否执行。
    if ControllerDeployPreviewMatches(active_item) then
        local plan = controller_deploy_preview.plan
        controller_deploy_preview.executing = true
        controller_deploy_last_tap_time = 0
        controller_deploy_last_tap_prefab = nil
        SayControllerTip(inst, "deploy_confirm", Text("deploy_preview_confirm"), 0.5)
        return DoControllerDeploy(pc, active_item, plan)
    end

    local plan = BuildControllerDeployPlan(pc, active_item)
    if plan == nil then
        SayControllerTip(inst, "deploy_preview_failed", Text("deploy_preview_failed"), 1.0)
        return true
    end

    controller_deploy_last_tap_time = G.GetTime ~= nil and G.GetTime() or 0
    controller_deploy_last_tap_prefab = active_item.prefab
    ShowControllerDeployPreview(pc, active_item, plan, false)
    return true
end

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

    -- 只接受 OnControl 传入的真实 X/检查控制；不接受 DoControllerInspectButton 的 nil control 兜底。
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

    -- 不再使用肩键+X。单击 X 仍交给原版检查；只有双击 X 才宣告环境目标。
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

local function IsDigitalControlPressed(name)
    local control = SafeRawGet(G, name)
    if control == nil then
        return false
    end

    -- 只读取手柄左侧十字方向键的原始数字输入，不再使用 CONTROL_INVENTORY_*，
    -- 避免右摇杆被手柄 mod 映射成库存方向键后误触发阵列切换。
    if G.TheSim ~= nil and G.TheSim.GetDigitalControl ~= nil and G.TheSim:GetDigitalControl(control) then
        return true
    end

    return false
end

local function IsAnyDigitalControlPressed(names)
    if names == nil then
        return false
    end

    for _, name in ipairs(names) do
        if IsDigitalControlPressed(name) then
            return true
        end
    end

    return false
end

local function TryControllerDeploySettingControl(pc, control, down)
    if not ENABLE_CONTROLLER_DEPLOY then
        return false
    end

    if not down or pc == nil or pc.inst == nil then
        return false
    end

    -- 阵列设置只响应左侧十字方向键“上”，不再响应左/右/下，避免误触。
    if not IsAnyDigitalControlPressed(GetPresetControls("dpad_up_raw")) then
        return false
    end

    -- 物理右肩键 R/RB + 上：阵列大小在 2×2、3×3、4×4、5×5、6×6、7×7、8×8 之间正向循环。
    if IsActualRightShoulderPressed() then
        return ShiftDeploySize(pc, 1)
    end

    -- 物理左肩键 L/LB + 上：阵列模式在“方形 / 直线 / 圆形密铺”之间循环。
    if IsActualLeftShoulderPressed() then
        return ShiftDeployMode(pc, 1)
    end

    return false
end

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
        self._controller_deploy_thread_active = false
        -- 所有队列清理路径都必须同时清理预览和恢复几何吸附。
        -- 如果是移动/B键/工具损坏等强制中止，还要同步清除行为学选中实体的高亮。
        local force_clear_selected = self._controller_force_clear_selected_on_clear == true
        if force_clear_selected then
            ClearControllerActionSelection(self)
        end
        if controller_deploy_preview ~= nil and controller_deploy_preview.plan ~= nil then
            ClearControllerDeployPreview(self.inst, true)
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

        local result = old_ClearActionThread(self, ...)
        self._controller_action_queue_info = nil
        if force_clear_selected then
            self._controller_force_clear_selected_on_clear = nil
        end
        return result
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
                ClearControllerActionSelection(self)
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
    local forward = GetControllerFacingVectors(inst)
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

    local active_item = GetActiveItemFromController(pc, aq)
    if active_item == nil then
        return false
    end

    -- 肥料保留“目标批量动作优先”，否则会影响手持肥料对植物的批量施肥。
    if IsFertilizerActiveItem(active_item) then
        return false
    end

    -- 树种、草根、浆果丛、墙、陷阱、地皮等可部署物，左肩键 + A 应优先进入部署/种植，
    -- 不应先对兔洞、容器、作物等环境实体生成 GIVE/STORE 等动作。
    return IsDeployableActiveItem(active_item, inst)
end

local function ShouldSkip(pc, rightclick)
    if pc == nil or pc.inst == nil then
        return true
    end

    -- 主动作使用物理左肩键 L/LB + A；副动作使用物理右肩键 R/RB + B，
    -- 避免旧映射键+B 抢占装备/角色技能。
    if rightclick then
        if not IsActualRightShoulderPressed() then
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

    if controller_deploy_preview ~= nil and controller_deploy_preview.plan ~= nil then
        ClearControllerDeployPreview(inst, true)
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
    local has_preview = controller_deploy_preview ~= nil and controller_deploy_preview.plan ~= nil
    local is_executing_preview = controller_deploy_preview ~= nil and controller_deploy_preview.executing == true
    local is_controller_deploy_queue = aq ~= nil and aq._controller_deploy_thread_active == true
    local has_geo_bypass = geometric_bypass_state ~= nil and (geometric_bypass_state.depth or 0) > 0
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
        return ForceStopControllerActionQueue(pc, Text("action_cancel_by_b"), false)
    end

    StopControllerDeployPreviewAndRestore(pc, Text("deploy_cancel"), false)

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

local function PatchPlayerController(pc)
    if pc == nil or pc._aq_controller_rb_compat_patched then
        return
    end

    pc._aq_controller_rb_compat_patched = true

    StartControllerButtonDebug(pc.inst)

    -- 右肩键或左肩键+方向键上：切换批量放置阵列设置
    local old_OnControl = pc.OnControl
    pc._aq_old_OnControl = old_OnControl

    pc.OnControl = function(self, control, down, ...)
        if self._aq_force_native_oncontrol then
            return old_OnControl(self, control, down, ...)
        end

        DebugControllerButtonFromOnControl(self.inst, control, down)

        if down and IsControllerMoveControl(control) then
            -- 移动键是玩家主动打断批量操作的信号。
            -- 必须在原版移动逻辑执行前，先清除剩余预览点、行为学高亮并恢复几何吸附。
            if G.AQ_CONTROLLER_AUTO_COOKING ~= nil then
                G.AQ_CONTROLLER_AUTO_COOKING.Stop(self, "autocook_stop_move", false)
            end
            if not ForceStopControllerActionQueue(self, Text("action_cancel_by_move"), false) then
                StopControllerDeployPreviewAndRestore(self, Text("deploy_interrupt_cleanup"), false)
            end
        end

        if down and IsControllerDPadUpControl(control) then
            controller_dpad_up_last_time = G.GetTime ~= nil and G.GetTime() or 0
        end

        if G.AQ_CONTROLLER_AUTO_COOKING ~= nil and G.AQ_CONTROLLER_AUTO_COOKING.TryControl(self, control, down) then
            return
        end

        if TryControllerBatchCraftControl(self, control, down) then
            return
        end

        if TryControllerDeploySettingControl(self, control, down) then
            return
        end

        -- 双击 X：快捷宣告当前环境检查目标；单击 X 保留原版检查。
        if TryControllerInspectAnnouncement(self, control, down) then
            return
        end

        return old_OnControl(self, control, down, ...)
    end

    -- 双击 X 只从 OnControl 中的真实检查键进入；不再在 DoControllerInspectButton 中兜底。
    -- 这样手柄 mod 的“物品栏双击上方向键宣告”不会误触发环境目标宣告。
    local old_DoControllerInspectButton = pc.DoControllerInspectButton
    if old_DoControllerInspectButton ~= nil then
        pc.DoControllerInspectButton = function(self, target, ...)
            return old_DoControllerInspectButton(self, target, ...)
        end
    end

    -- 左肩键 L/LB + A：
    -- 1）手持非肥料类可部署物时，优先批量部署/种植，避免树种、草根等被 GIVE 给环境实体；
    -- 2）肥料、食物、修理材料等仍优先走当前目标的批量动作；
    -- 3）没有可排队目标动作时，再回退到阵列批量放置。
    local old_DoControllerActionButton = pc.DoControllerActionButton
    pc._aq_old_DoControllerActionButton = old_DoControllerActionButton

    pc.DoControllerActionButton = function(self, ...)
        if self._aq_force_native_controller_action then
            return old_DoControllerActionButton(self, ...)
        end

        -- 手持树种、草根、浆果丛、墙、陷阱、地皮等可部署物时，左肩键 + A 优先进入部署/种植逻辑。
        if ShouldPrioritizeControllerDeploy(self) and TryControllerDeploy(self) then
            return
        end

        -- 非部署物，或肥料类物品，仍然优先走目标批量动作。
        -- 这样手拿肥料时，左肩键 + A 仍可批量施肥。
        if (TRIGGER_BUTTON == "action" or TRIGGER_BUTTON == "both")
            and TryControllerActionQueue(self, false, nil) then
            return
        end

        -- 没有可批量交互目标时，再尝试批量部署。
        if TryControllerDeploy(self) then
            return
        end

        return old_DoControllerActionButton(self, ...)
    end

    -- 实际右肩键 + B：触发副动作队列。
    -- 旧映射键+B 不再被本兼容层接管，避免覆盖手中装备/角色技能的快捷释放。
    local old_DoControllerAltActionButton = pc.DoControllerAltActionButton

    pc.DoControllerAltActionButton = function(self, target, ...)
        -- B：在本兼容层批量放置/种植预览或执行期间，用于取消队列并恢复几何吸附。
        -- 这只影响我们的左肩键+A 批量放置/种植，不会重新占用旧映射键+B 装备技能。
        if TryCancelControllerDeployByAltAction(self) then
            return
        end

        if (TRIGGER_BUTTON == "alt" or TRIGGER_BUTTON == "both")
            and TryControllerActionQueue(self, true, target) then
            return
        end

        return old_DoControllerAltActionButton(self, target, ...)
    end
end

AddPlayerPostInit(function(inst)
    inst:DoTaskInTime(0, function()
        if G.ThePlayer ~= nil
            and inst == G.ThePlayer
            and inst.components ~= nil
            and inst.components.playercontroller ~= nil then

            if ENABLE_BATCH_CRAFT then
                PatchBuilderForCraftRecord(inst)
            end
            PatchPlayerController(inst.components.playercontroller)
        end
    end)
end)
