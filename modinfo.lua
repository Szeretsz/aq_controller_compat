name = "Action Queue Controller Compat"
description = "手柄行为队列兼容层：左肩键+A 批量主动作/批量放置，右肩键+B 批量副动作，右肩键+RT 批量制作，双击 X 宣告，B 可取消当前批量预览或队列。已加入大功能开关与集中提示文本；普通批量制作仅开始提示，不再统计虚高数量；新增 Switch实测/保守模式手柄映射预设。"
author = "Scarlet"
version = "1.2.1-showme-native-tooltip"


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
        name = "controller_preset",
        label = "手柄映射预设",
        hover = "选择手柄控制码识别方式。Switch实测按当前上传的按键映射表设置；保守模式只保留最少控制码，适合误触时使用。",
        options =
        {
            {description = "Switch实测", data = "switch_tested", hover = "使用当前测试表中的 Switch 手柄映射：左肩、右肩、RT、十字键上等按实测控制码识别。"},
            {description = "保守模式", data = "safe", hover = "只使用最少控制码，降低误触风险；若某些组合键不响应，再切回 Switch实测。"},
        },
        default = "switch_tested",
    },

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
        name = "enable_batch_craft",
        label = "启用批量制作",
        hover = "启用右肩键+RT 批量制作功能，包括配方和皮肤记录，以及陶轮雕像批量流程。",
        options =
        {
            {description = "开启", data = true},
            {description = "关闭", data = false},
        },
        default = true,
    },

    {
        name = "enable_announce",
        label = "启用双击X宣告",
        hover = "启用双击 X 宣告环境目标信息。关闭后 X 键交回原版检查逻辑。",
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
