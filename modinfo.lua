name = "Action Queue Controller Compat"
description = "手柄行为队列兼容层：LB+A 批量主动作/放置，RB+B 或 LB+B 批量副动作/耕地，RB+RT 批量制作/做饭，双击检查键宣告。支持做饭范围、耕地范围快捷切换和阵列设置记忆。"
author = "Scarlet"
version = "1.3.2"


icon_atlas = "modicon.xml"
icon = "modicon.tex"

api_version = 10
dst_compatible = true
client_only_mod = true
all_clients_require_mod = false
server_only_mod = false

-- 尽量最后加载，确保手柄 mod、行为学 mod 和相关界面改动已经加载
priority = -999999

configuration_options =
{
    {
        name = "trigger_button",
        label = "批量目标动作入口",
        hover = "选择启用主动作、副动作或两者。副动作组合键由下方设置决定。",
        options =
        {
            {description = "仅批量主动作", data = "action", hover = "只启用 LB+A 批量主动作。"},
            {description = "仅批量副动作", data = "alt", hover = "只启用选定组合键的批量副动作。"},
            {description = "主动作和副动作", data = "both", hover = "同时启用批量主动作和批量副动作。"},
        },
        default = "both",
    },

    {
        name = "alt_action_button",
        label = "批量副动作组合键",
        hover = "选择批量副动作使用的物理肩键，批量耕地跟随此设置。B 单键仍用于取消队列。",
        options =
        {
            {description = "RB+B（右肩键+B）", data = "rb"},
            {description = "LB+B（左肩键+B）", data = "lb"},
        },
        default = "rb",
    },

    {
        name = "enable_controller_action_queue",
        label = "启用批量目标动作",
        hover = "启用 LB+A 主动作队列和选定组合键的副动作队列。关闭后不影响批量放置/种植/耕地。",
        options =
        {
            {description = "开启", data = true},
            {description = "关闭", data = false},
        },
        default = true,
    },

    {
        name = "enable_controller_deploy",
        label = "启用批量放置/种植/耕地",
        hover = "启用批量放置、种植、耕地、阵列预览和设置快捷切换。",
        options =
        {
            {description = "开启", data = true},
            {description = "关闭", data = false},
        },
        default = true,
    },

    {
        name = "enable_deploy_preview_confirm",
        label = "阵列预览二次确认",
        hover = "开启后，批量放置/种植/耕地会先显示阵列预览，再次按批量键才执行；关闭后显示预览后立即执行。",
        options =
        {
            {description = "开启", data = true},
            {description = "关闭", data = false},
        },
        default = true,
    },

    {
        name = "enable_batch_craft",
        label = "启用批量制作",
        hover = "启用右肩键+RT 批量制作功能，包括配方和皮肤记录，陶轮雕像批量制作，以及批量做饭功能。",
        options =
        {
            {description = "开启", data = true},
            {description = "关闭", data = false},
        },
        default = true,
    },

    {
        name = "auto_cooking_range",
        label = "自动做饭搜索范围",
        hover = "设置自动做饭和持续收锅搜索锅具的半径，单位为游戏距离。不会扩大打开箱子的供料距离。",
        options =
        {
            {description = "4", data = 4},
            {description = "6（默认）", data = 6},
            {description = "8", data = 8},
            {description = "12", data = 12},
        },
        default = 6,
    },

    {
        name = "till_search_radius",
        label = "初始耕地范围",
        hover = "从起始地皮中心搜索农田。手持锄头且站在农田上时，RB+方向键上循环切换范围。修改此配置会覆盖记忆中的耕地范围。",
        options =
        {
            {description = "仅脚下地皮", data = 0},
            {description = "半径4", data = 4},
            {description = "半径8", data = 8},
            {description = "半径12", data = 12},
            {description = "半径16（默认）", data = 16},
        },
        default = 16,
    },

    {
        name = "remember_array_settings",
        label = "记住上次阵列设置",
        hover = "在此客户端跨世界记住放置/种植的模式和大小、耕地模式和范围。关闭后不读取或保存记忆，每次进入游戏使用初始设置。",
        options =
        {
            {description = "开启", data = true},
            {description = "关闭", data = false},
        },
        default = true,
    },

    {
        name = "enable_announce",
        label = "启用双击检查键宣告",
        hover = "启用双击检查键宣告环境目标信息。关闭后检查键交回原版检查逻辑。",
        options =
        {
            {description = "开启", data = true},
            {description = "关闭", data = false},
        },
        default = true,
    },

    {
        name = "enable_target_cycle",
        label = "启用手柄目标切换",
        hover = "启用后，按住 RB 并向左/右拨动左摇杆，可以在近距离或堆叠的可交互目标之间切换。",
        options =
        {
            {description = "开启", data = true},
            {description = "关闭", data = false},
        },
        default = true,
    },

    {
        name = "enable_geometric_bypass",
        label = "启用几何网格兼容",
        hover = "批量种植时临时绕过几何网格吸附，防止手柄预览点偏移。关闭后批量种植仍可运行，但不再主动绕过几何网格。",
        options =
        {
            {description = "开启", data = true},
            {description = "关闭", data = false},
        },
        default = true,
    },

    {
        name = "controller_button_debug",
        label = "手柄按键调试提示",
        hover = "打开后，每按一个手柄按键，角色会提示当前触发的 DST CONTROL_XXX 和手柄 mod CHANGE_CONTROL_XXX。建议仅测试时开启，测试完成后关闭，避免刷屏。",
        options =
        {
            {description = "关闭", data = false, hover = "不显示按键调试提示。"},
            {description = "开启", data = true, hover = "显示当前按键触发的控制接口名称。"},
        },
        default = false,
    },
}
