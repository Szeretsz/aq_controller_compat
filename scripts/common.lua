local function MakeCommon(deps)
local G = deps.G
local CONTROLLER_PRESET_CONFIG = deps.CONTROLLER_PRESET_CONFIG
local ENABLE_GEOMETRIC_BYPASS = deps.ENABLE_GEOMETRIC_BYPASS
local ALT_ACTION_BUTTON = deps.ALT_ACTION_BUTTON

local UNSELECTABLE_TAGS = {"DECOR", "FX", "INLIMBO", "NOCLICK", "player"}
local ANNOUNCE_SKIP_TAGS = {"DECOR", "FX", "INLIMBO", "NOCLICK"}

-- 集中管理手柄兼容层的提示文本。
-- 只集中“玩家可见提示”，不改变任何执行逻辑。
local TEXT =
{
    deploy_text_circle = "阵列：{size}圈 {mode}（中心算起）",
    deploy_text_grid = "阵列：{size}×{size} {mode}",
    deploy_text_line = "阵列：1×{size} {mode}",
    setting_summary = "阵列设置：{text}",

    deploy_preview_clear = "批量预览：已清除",
    deploy_preview_empty = "批量预览：无可显示点位",
    deploy_preview_cancel_item = "批量预览：物品变化，已取消",
    deploy_preview_cancel_empty = "批量预览：点位失效，已取消",
    deploy_preview_failed = "批量预览：无法生成点位",
    deploy_preview_confirm = "批量预览：已确认，开始执行",
    deploy_preview_summary = "{prefix}{mode} 点位={total}{circle}{shown}；再次按左肩键+A确认",
    deploy_preview_summary_auto = "{prefix}{mode} 点位={total}{circle}{shown}",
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
    deploy_cancel = "B键取消：已停止批量操作并恢复几何吸附",

    till_setting_summary = "耕地设置：{mode} 范围={range}",
    till_range_current_tile = "仅脚下地皮",
    till_range_radius = "半径{radius}",
    till_preview_summary = "{prefix}耕地 {mode} 范围={range} 地皮={tiles} 点位={total}{shown}；再次按{combo}确认",
    till_preview_summary_auto = "{prefix}耕地 {mode} 范围={range} 地皮={tiles} 点位={total}{shown}",
    till_preview_confirm = "耕地预览：已确认，开始执行",
    till_preview_failed = "耕地预览：无法生成点位",
    till_prepare = "批量耕地：{mode} 地皮={tiles} 点位={total}，准备执行",
    till_begin = "批量耕地：开始处理 {tiles} 块地皮，点位={total}",
    till_progress = "批量耕地：已耕={done} 跳过={skipped} 总点位={total} 已处理地皮={tiles_done}/{tiles}",
    till_tile_progress = "批量耕地：已处理地皮 {done}/{total}，已耕={tilled} 跳过={skipped}",
    till_done = "批量耕地完成：地皮={tiles} 已耕={sent} 跳过={skipped}（含超时点={failed}）",
    till_stop = "批量耕地中止：{reason}",
    till_stop_player = "角色无效、死亡或已变为幽灵",
    till_stop_tool = "没有可用的耕地工具",
    till_stop_api = "耕地动作接口不可用",
    till_tile_timeout = "批量耕地：当前地皮动作超时，跳过剩余点位并继续下一块",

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
    autocook_target_lost = "自动做饭：人物或锅具已不可用，已停止",
    autocook_container_closed = "自动做饭：锅已关闭且无法恢复，已停止，锅内材料保留",
    autocook_recipe_changed = "自动做饭：锅内材料或配方不匹配，已停止，请检查锅内食材",
    autocook_missing_items = "自动做饭：缺少配方材料，已停止，锅内材料保留",
    autocook_fill_timeout = "自动做饭：等待放料确认超时，已停止，请检查锅内食材",
    autocook_cook_timeout = "自动做饭：未确认开煮，已停止，锅内材料保留",
    autocook_action_timeout = "自动做饭：等待锅具响应超时，已停止",
    autocook_no_space = "自动做饭：背包已满，无法清空锅，已停止",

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

local CONTROLLER_ACTIVE_TIMEOUT = 5.0
local controller_last_input_time = -999
local controller_connected_known = nil

local function GetTime()
    return G.GetTime ~= nil and G.GetTime() or 0
end

local function InterpretControllerConnectionResult(value)
    local valuetype = type(value)
    if valuetype == "boolean" then
        return value
    elseif valuetype == "number" then
        return value >= 0
    elseif valuetype == "string" then
        return value ~= "" and value ~= "none"
    end

    return nil
end

local function TryControllerConnectionMethod(obj, method_name)
    local fn = obj ~= nil and obj[method_name] or nil
    if type(fn) ~= "function" then
        return nil
    end

    local ok, result = SafePCall(function()
        return fn(obj)
    end)
    if not ok then
        return nil
    end

    return InterpretControllerConnectionResult(result)
end

local function IsControllerConnected()
    local input = SafeRawGet(G, "TheInput")
    local proxy = SafeRawGet(G, "TheInputProxy")
    local sim = SafeRawGet(G, "TheSim")
    local method_names =
    {
        "ControllerAttached",
        "IsControllerAttached",
        "IsControllerConnected",
        "ControllerConnected",
        "IsAnyControllerConnected",
        "HasController",
        "GetControllerID",
    }

    for _, obj in pairs({input = input, proxy = proxy, sim = sim}) do
        for _, method_name in ipairs(method_names) do
            local connected = TryControllerConnectionMethod(obj, method_name)
            if connected ~= nil then
                controller_connected_known = true
                return connected
            end
        end
    end

    controller_connected_known = false
    return false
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

IsControlPressedByNames = function(names)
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

local function IsBatchAltModifierPressed()
    if ALT_ACTION_BUTTON == "lb" then
        return IsActualLeftShoulderPressed()
    end
    return IsActualRightShoulderPressed()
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

local function IsControllerActivationControl(control)
    if control == nil then
        return false
    end

    if IsControlValueInNames(control, GetPresetControls("left_shoulder"))
        or IsControlValueInNames(control, GetPresetControls("right_shoulder"))
        or IsControlValueInNames(control, GetPresetControls("right_trigger"))
        or IsControlValueInNames(control, GetPresetControls("inspect"))
        or IsControlValueInNames(control, GetPresetControls("dpad_up"))
        or IsControlValueInNames(control, GetPresetControls("dpad_up_raw")) then

        return true
    end

    local extra_names =
    {
        "CONTROL_FOCUS_UP",
        "CONTROL_FOCUS_DOWN",
        "CONTROL_FOCUS_LEFT",
        "CONTROL_FOCUS_RIGHT",
        "CONTROL_INVENTORY_UP",
        "CONTROL_INVENTORY_DOWN",
        "CONTROL_INVENTORY_LEFT",
        "CONTROL_INVENTORY_RIGHT",
        "CONTROL_INVENTORY_EXAMINE",
        "CONTROL_ACTION",
        "CONTROL_CONTROLLER_ACTION",
        "CONTROL_CONTROLLER_ALTACTION",
        "CONTROL_ACCEPT",
        "CONTROL_MENU_ACCEPT",
        "CONTROL_CANCEL",
    }

    for _, name in ipairs(extra_names) do
        local value = SafeRawGet(G, name)
        if value ~= nil and control == value then
            return true
        end
    end

    return false
end

local NoteControllerActivity

local function NoteControllerControl(control, down)
    if not down or not IsControllerActivationControl(control) then
        return false
    end

    return NoteControllerActivity(false)
end

NoteControllerActivity = function(from_controller_ui)
    if from_controller_ui == true
        or IsControllerConnected()
        or controller_connected_known == false then

        controller_last_input_time = GetTime()
        return true
    end

    return false
end

local function IsControllerActive()
    local connected = IsControllerConnected()
    if not connected and controller_connected_known ~= false then
        return false
    end

    return GetTime() - controller_last_input_time <= CONTROLLER_ACTIVE_TIMEOUT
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
-- 双击检查键：宣告环境中的检查目标；不再使用肩键+检查键宣告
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



return {
    UNSELECTABLE_TAGS = UNSELECTABLE_TAGS,
    ANNOUNCE_SKIP_TAGS = ANNOUNCE_SKIP_TAGS,
    TALL_TREE_PREFABS = TALL_TREE_PREFABS,
    Text = Text,
    TableHasAnyValue = TableHasAnyValue,
    IsValidEntity = IsValidEntity,
    SafeRawGet = SafeRawGet,
    SafePCall = SafePCall,
    GetPresetControls = GetPresetControls,
    ForceRestoreGeometricSnapBypass = ForceRestoreGeometricSnapBypass,
    BeginGeometricSnapBypass = BeginGeometricSnapBypass,
    RestoreControllerGeometricBypass = RestoreControllerGeometricBypass,
    WithGeometricSnapBypassed = WithGeometricSnapBypassed,
    IsGeometricBypassActive = function()
        return geometric_bypass_state ~= nil and (geometric_bypass_state.depth or 0) > 0
    end,
    IsActualLeftShoulderPressed = IsActualLeftShoulderPressed,
    IsActualRightShoulderPressed = IsActualRightShoulderPressed,
    IsBatchAltModifierPressed = IsBatchAltModifierPressed,
    IsControllerBuildControl = IsControllerBuildControl,
    IsControllerCraftingMenuOpen = IsControllerCraftingMenuOpen,
    IsControllerAnnounceModifierPressed = IsControllerAnnounceModifierPressed,
    IsControllerInspectControl = IsControllerInspectControl,
    IsControllerDPadUpControl = IsControllerDPadUpControl,
    IsControllerMoveControl = IsControllerMoveControl,
    NoteControllerActivity = NoteControllerActivity,
    NoteControllerControl = NoteControllerControl,
    IsControllerConnected = IsControllerConnected,
    IsControllerActive = IsControllerActive,
    IsControllerConnectionKnown = function()
        return controller_connected_known == true
    end,
    IsCurrentAnim = IsCurrentAnim,
    SayByPlayer = SayByPlayer,
    SayControllerTip = SayControllerTip,
    CountTableValues = CountTableValues,
    GetActionDisplayText = GetActionDisplayText,
    ShouldSayCountProgress = ShouldSayCountProgress,
    FormatActionQueueProgress = FormatActionQueueProgress,
    SayActionQueueProgress = SayActionQueueProgress,
    AdvanceActionQueueProgress = AdvanceActionQueueProgress,
}
end

return MakeCommon
