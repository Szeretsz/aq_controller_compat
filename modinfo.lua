name = "Action Queue Controller Compat"
description = "手柄行为队列兼容层：左肩键+A 批量主动作/批量放置，右肩键+B 批量副动作，右肩键+RT 批量制作，双击检查键宣告，B 可取消当前批量预览或队列。已加入大功能开关与集中提示文本；"
author = "Scarlet"
version = "1.2.3"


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
        label = "批量目标动作触发键",
        hover = "选择是否启用左肩键+A 主动作队列、右肩键+B 副动作队列，或两者都启用。",
        options =
        {
            {description = "仅左肩键+A", data = "action", hover = "只启用批量主动作。"},
            {description = "仅右肩键+B", data = "alt", hover = "只启用批量副动作。"},
            {description = "左肩键+A / 右肩键+B", data = "both", hover = "同时启用批量主动作和批量副动作。"},
        },
        default = "both",
    },

    {
        name = "enable_controller_action_queue",
        label = "启用批量目标动作",
        hover = "启用左肩键+A 主动作队列、右肩键+B 副动作队列。关闭后不影响批量放置/种植。",
        options =
        {
            {description = "开启", data = true},
            {description = "关闭", data = false},
        },
        default = true,
    },

    {
        name = "enable_controller_deploy",
        label = "启用批量放置/种植",
        hover = "启用左肩键+A 的批量放置、种植、阵列预览和阵列设置切换。",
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
        name = "enable_showme_bridge",
        label = "启用 ShowMe 手柄提示",
        hover = "启用后，使用手柄选中物品栏物品或环境目标时，显示 ShowMe 的物品信息。",
        options =
        {
            {description = "开启", data = true},
            {description = "关闭", data = false},
        },
        default = true,
    },

    {
        name = "showme_inventory_y_offset",
        label = "ShowMe物品栏提示高度",
        hover = "调整手柄选中物品栏物品时，ShowMe提示文本的上下位置。正数向上，负数向下。",
        options =
        {
            {description = "下移80", data = -80},
            {description = "下移40", data = -40},
            {description = "下移20", data = -20},
            {description = "默认", data = 0},
            {description = "上移20", data = 20},
            {description = "上移40", data = 40},
            {description = "上移80", data = 80},
        },
        default = 0,
    },

    {
        name = "showme_world_y_offset",
        label = "ShowMe环境提示高度",
        hover = "调整手柄选中环境目标时，ShowMe提示文本的上下位置。正数向上，负数向下。",
        options =
        {
            {description = "下移80", data = -80},
            {description = "下移40", data = -40},
            {description = "下移20", data = -20},
            {description = "默认", data = 0},
            {description = "上移20", data = 20},
            {description = "上移40", data = 40},
            {description = "上移80", data = 80},
        },
        default = 0,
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
