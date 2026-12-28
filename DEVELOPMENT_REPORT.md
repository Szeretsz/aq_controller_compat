# Action Queue Controller Compat 开发报告

日期：2026-06-02

## 一、项目现状

`aq_controller_compat` 当前是一个 DST 客户端手柄兼容层，版本号为 `1.2.6`。它通过 `modmain.lua` 装配多个独立脚本模块，把手柄输入转译为 Action Queue 队列、DST 原生控制器动作、制作栏动作和快捷宣告。

项目当前不是单一“手柄行为队列”功能，而是已经扩展为以下能力集合：

- 批量主动作。
- 批量副动作。
- 批量放置与批量种植。
- 批量耕地。
- 阵列预览、二次确认和阵列设置切换。
- 批量制作。
- 陶轮雕像批量制作。
- 自动做饭。
- 双击检查键快捷宣告。
- 几何网格临时绕过与统一恢复。
- 手柄按键调试。

## 二、模块结构

| 文件 | 职责 |
| --- | --- |
| `modmain.lua` | 读取配置，加载公共函数和各功能模块，向 `GLOBAL` 暴露模块实例 |
| `scripts/common.lua` | 公共文本、控制器预设、实体校验、按键判定、几何网格绕过、提示节流 |
| `scripts/controller_settings.lua` | 客户端阵列设置记忆、值校验、异步读写合并与初始配置优先级 |
| `scripts/controller_patch.lua` | Patch `playercontroller` 和部分 UI 控件，接管手柄控制入口 |
| `scripts/action_queue.lua` | 批量主动作 / 副动作、同类目标选择、队列清理、工具损坏处理 |
| `scripts/deploy.lua` | 批量放置、种植、耕地、预览标记、阵列设置、几何网格恢复 |
| `scripts/batch_craft.lua` | 批量制作、配方/皮肤记录、陶轮雕像批量状态机 |
| `scripts/auto_cooking.lua` | 自动做饭、自动收锅、材料检查、锅具兼容 |
| `scripts/announce.lua` | 双击检查键宣告环境目标信息 |
| `scripts/showme_bridge.lua` | 旧版提示桥接，已停用 |
| `scripts/button_debug.lua` | 输出当前按键触发的 `CONTROL_XXX` / `CHANGE_CONTROL_XXX` |

## 三、输入接管路径

`controller_patch.lua` 是当前核心入口。

- `pc:DoControllerActionButton()`：处理物理左肩键 + A。优先批量放置，其次批量主动作，再兜底批量放置，最后回到原版 A。
- `pc:DoControllerAltActionButton()`：处理 B。按配置使用 RB+B 或 LB+B 触发副动作和耕地；优先批量耕地，其次取消当前队列 / 预览 / 自动做饭，再尝试批量副动作，最后回到原版 B。
- `pc:OnControl()`：处理移动打断、阵列设置、自动做饭、批量制作、快捷宣告和按键调试。
- UI 控件 `OnControl()`：拦截肩键 + 十字键上造成的检查/物品栏误触，并在设置切换后短时间抑制检查键。

当前按键设计以物理按键为准，避免历史变量名 `RB/LB` 和实际手柄映射混淆。

## 四、主要功能实现

### 1. 批量主动作 / 副动作

`action_queue.lua` Patch 了 Action Queue 组件。

关键实现：

- `ControllerRBCherryPickEntity()` 从当前手柄目标建立独立 `click_info`，不污染原 Action Queue 的鼠标双击状态。
- `SelectNearbySameTargets()` 按 `prefab + action` 选择目标，部分场景使用更细规则。
- 副动作队列要求 `real_rightclick == true`，禁止回退到主动作。
- 工具损坏后如果没有重新装备，会停止队列并清除高亮。
- `ClearActionThread()` 被增强为统一清理预览、选中高亮和几何网格状态。

已覆盖特殊目标：

- 石果灌木采摘 / 砸碎状态。
- 高大树。
- 高大大理石树。
- 肥料跨 prefab 批量施肥。
- 手柄目标为空时按玩家面向查找附近可用目标。

### 2. 批量放置 / 种植

`deploy.lua` 中 `BuildControllerDeployPlan()` 负责生成计划。

当前模式：

- 方形。
- 前方直线。
- 圆形三角晶格密铺。

当前大小：`2` 到 `8` 循环。模式和大小支持客户端本地记忆，与耕地模式及范围分别保存。

实现要点：

- 普通放置以手柄 placer / fake placer 位置为中心，失败时使用玩家面前位置。
- 圆形密铺把 UI 中的“第 1 圈”解释为中心点。
- 地皮按地块中心吸附，墙和栅栏按 0.5 网格吸附。
- 优先读取 `DeploySpacingRadius()`，只在必要时使用兜底间距表。
- 预览使用 `reticuleaoe` / `reticuleaoeping`，最多显示 190 个点。
- 开启二次确认时，第一次按键只显示预览，松开后再次按键才执行。

圆形种植额外流程：

1. 准备点位。
2. 持续绕过几何网格吸附。
3. 移动到中心。
4. 主路径种植。
5. 两轮失败点重试。
6. 两轮全局补扫。
7. 恢复几何网格。

### 3. 批量耕地

`TryControllerTill()` 默认使用物理右肩键 + B 触发，可随副动作配置改为物理左肩键 + B。

条件：

- 启用 `enable_controller_deploy`。
- 配置选定的物理肩键按下。
- 玩家手持锄头类工具。
- 玩家站在农田地皮上。
- 当前没有 Action Queue 线程。

模式：

- `3×3`
- `4×4`
- 单地皮 10 坑

耕地从玩家所在地皮中心搜索范围内的农田，支持仅脚下地皮、半径4 / 8 / 12 / 16（默认16），会检查 `CanTillSoilAtPoint()` 并跳过已有土坑。手持锄头且站在农田上时，RB+方向键上循环范围，其他情况继续切换普通阵列大小。待确认预览随设置刷新，执行中的计划保持确认时的范围和模式。

### 4. 批量制作

`batch_craft.lua` 当前解决了手柄制作栏焦点不稳定的问题。

实现要点：

- Patch `builder.MakeRecipeFromMenu()`、`MakeRecipeAtPoint()`、`MakeRecipe()`、`BufferBuild()` 记录最近配方。
- 递归读取当前焦点控件、配方弹窗、详情面板和皮肤控件。
- 皮肤字段会做清洗，避免把配方名或产物名误当成皮肤。
- 普通批量制作循环调用 `builder:MakeRecipeFromMenu(recipe, skin)`，直到材料不足。
- 建筑 / placer 配方被拒绝，交给批量放置。

### 5. 陶轮雕像批量

陶轮雕像由 `TryControllerBatchSculpt()` 专门处理。

原因：陶轮制作不是简单的连续 `MakeRecipeFromMenu()`，它涉及把基底给陶轮、进入陶轮制作栏、收取背部雕像和丢弃重物。

状态机步骤：

- 查找附近陶轮。
- 检查 `rocks` 数量。
- 查找 `marble` 或 `cutstone` 基底。
- 使用 `GIVE` 把基底放入陶轮。
- 尝试打开陶轮制作栏。
- 调用 `MakeRecipeFromMenu(recipe, skin)`。
- 等待雕像出现在 BODY 槽或从陶轮收取。
- 使用手柄/物品栏丢弃接口清空 BODY 槽。
- 等待状态刷新后进入下一轮。

### 6. 自动做饭

`auto_cooking.lua` 使用物理右肩键 + RT 触发，并优先于普通批量制作处理锅具场景。

支持锅具：

- `cookpot`
- `portablecookpot`
- `portablespicer`
- `archive_cookpot`
- `deluxpot`
- `medal_cookpot`
- 外部 `AUTO_COOKING_COOKWARES` 扩展。

能力：

- 从当前打开锅具记录配方。
- 根据最近配方寻找附近锅具。
- 检查背包、溢出容器和打开容器内材料。
- 自动清空锅具。
- 自动填料、点击按钮、等待 cooking 状态。
- 自动收获附近完成的锅。
- 材料不足时进入收获模式或无尽收获模式。
- 移动或 B 键取消。

### 7. 快捷宣告

`announce.lua` 改为双击检查键触发，不再使用肩键 + 检查键。

宣告目标来源优先级：

1. `GetControllerInspectTarget()`
2. `GetInspectTarget()`
3. `controller_inspect_target`
4. `GetControllerTarget()`
5. `controller_target`
6. `GetControllerAltTarget()`
7. `controller_alt_target`
8. 鼠标世界目标兜底
9. 玩家面向方向附近目标兜底

宣告文本包含目标名、堆叠数量、距离、生命值和附近同 prefab 数量。

### 8. Show Me 手柄提示

Show Me 1.0.0 已自带手柄提示。本模组不再加载旧桥接，旧配置中的开关和高度设置不再生效。

### 9. 几何网格绕过

`common.lua` 中的几何网格绕过使用引用计数临时替换 `TheInput:IsKeyDown()`。

实现特点：

- 支持常见 Geometric Placement workshop id。
- 读取 `CTRL` 配置判断 Ctrl 是临时开启还是临时关闭吸附。
- 支持嵌套调用。
- `WithGeometricSnapBypassed()` 使用 `SafePCall()` 保证异常后恢复。
- 队列取消、移动打断、线程清理都会调用强制恢复。

## 五、配置项检查

当前 `modinfo.lua` 暴露配置：

- `trigger_button`
- `alt_action_button`
- `enable_controller_action_queue`
- `enable_controller_deploy`
- `enable_deploy_preview_confirm`
- `enable_batch_craft`
- `auto_cooking_range`
- `till_search_radius`
- `remember_array_settings`
- `enable_announce`
- `enable_target_cycle`
- `enable_geometric_bypass`
- `controller_button_debug`


## 六、当前问题与风险

1. 旧 `README.md` 存在乱码和过期结构说明，已按当前脚本结构重写。
2. `modinfo.lua` 的描述较简略，没有完整展开自动做饭和耕地模式；完整功能已在 README 中补全。
3. 项目依赖 Action Queue 的 `actionqueuer` 组件，但 `modinfo.lua` 没有声明硬依赖；用户未启用 Action Queue 时，核心功能会失效。
4. 自动做饭和陶轮批量制作涉及大量 UI / replica / RPC 兜底逻辑，最容易受 DST 更新和其他 UI Mod 影响。
5. 当前控制器预设固定为 `switch_tested`，没有在 `modinfo.lua` 暴露 `safe` 预设切换。

## 七、测试建议

建议测试矩阵：

- 手柄映射：Switch 手柄、Xbox 手柄、开启 / 关闭 Controller Switch 类 Mod。
- 基础动作：砍树、挖矿、采集、捡取、施肥、铲除、锤击。
- 放置：树苗、草根、浆果丛、墙、栅栏、陷阱、地皮。
- 种植：圆形密铺 2 到 8 圈，有障碍物和无障碍物各测一轮。
- 耕地：3×3、4×4、单地皮10坑，含已有土坑场景。
- 制作：普通可堆叠物、带皮肤物品、建筑配方、材料不足。
- 陶轮：大理石基底、石砖基底、背部槽已有雕像、材料耗尽。
- 做饭：普通锅、便携锅、调味站、多个锅、打开箱子供料、背包满。
- 取消：B 取消、移动打断、工具损坏、物品耗尽、Action Queue 正在执行。
- 兼容：开启 / 关闭 Geometric Placement、开启 / 关闭 ShowMe。

## 八、文档调整结果

本次文档调整：

- 重写 `README.md`，删除乱码和旧结构说明。
- 新增 `DEVELOPMENT_REPORT.md`，记录当前功能、模块职责、实现要点、配置项、风险和测试建议。
- README 面向玩家使用；开发报告面向后续维护与功能验收。

## 九、1.2.6 配置与阵列记忆

- 新增 `alt_action_button`：RB+B（默认）或 LB+B，副动作与批量耕地共用判定；制作、做饭仍使用 RB+RT。
- 新增 `auto_cooking_range`：4 / 6（默认）/ 8 / 12，替换找锅、批次筛选和持续收锅搜索半径，保留原有供料与收锅距离检查。
- 新增 `till_search_radius`：0（仅脚下地皮）/ 4 / 8 / 12 / 16（默认）。手持锄头且站在农田上时，RB+方向键上循环切换；其他情况继续切换普通阵列大小。
- 新增 `remember_array_settings`，默认开启。`controller_settings.lua` 使用 `TheSim:GetPersistentString` / `SetPersistentString` 在客户端保存四项语义值，不保存预览或任务。关闭后不读写记忆。
- 保存数据带版本和初始耕地范围基准；初始范围配置变化时仅覆盖记忆中的耕地范围。迟到的读取结果不会覆盖已操作的设置，异步写入串行合并，非法数据回退到初始值。
- 仅待确认的预览随设置刷新；执行中的计划保持确认时的模式与范围，设置变更用于下一批。

验证：Lua 5.1 编译、完整入口装配及模拟客户端/服务器回归测试共 46 项通过（`python -m unittest discover -s tests -v`，需安装 `lupa`）。覆盖范围枚举、快捷键上下文分流、预览刷新、执行计划固定、做饭搜索参数、配置优先级与异步持久化。尚未进行游戏内实机验证，需重点检查 LB+B 与装备/角色技能的冲突，以及退出重进后的记忆恢复。
