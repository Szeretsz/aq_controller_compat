local function MakeControllerDeploy(deps)
local G = deps.G
local SETTINGS = deps.SETTINGS
local IsBatchAltModifierPressed = deps.IsBatchAltModifierPressed
local ALT_ACTION_COMBO = deps.ALT_ACTION_BUTTON == "lb" and "LB+B" or "RB+B"
local ENABLE_CONTROLLER_DEPLOY = deps.ENABLE_CONTROLLER_DEPLOY
local ENABLE_DEPLOY_PREVIEW_CONFIRM = deps.ENABLE_DEPLOY_PREVIEW_CONFIRM ~= false
local ENABLE_GEOMETRIC_BYPASS = deps.ENABLE_GEOMETRIC_BYPASS
local SafeRawGet = deps.SafeRawGet
local SafePCall = deps.SafePCall
local Text = deps.Text
local SayByPlayer = deps.SayByPlayer
local SayControllerTip = deps.SayControllerTip
local TableHasAnyValue = deps.TableHasAnyValue
local ShouldSayCountProgress = deps.ShouldSayCountProgress
local GetPresetControls = deps.GetPresetControls
local IsActualLeftShoulderPressed = deps.IsActualLeftShoulderPressed
local IsActualRightShoulderPressed = deps.IsActualRightShoulderPressed
local WithGeometricSnapBypassed = deps.WithGeometricSnapBypassed
local BeginGeometricSnapBypass = deps.BeginGeometricSnapBypass
local RestoreControllerGeometricBypass = deps.RestoreControllerGeometricBypass
local ForceRestoreGeometricSnapBypass = deps.ForceRestoreGeometricSnapBypass
local IsGeometricBypassActive = deps.IsGeometricBypassActive

local CONTROLLER_DEPLOY_THREAD_ID = "aq_controller_compat_deploy_thread"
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
local CONTROLLER_TILL_MODES =
{
    {key = "farm3x3", label = "3×3"},
    {key = "farm4x4", label = "4×4"},
    {key = "tile10", label = "单地皮10坑"},
}
local TILL_TOOL_PREFABS =
{
    farm_hoe = true,
    golden_farm_hoe = true,
    fumarole_farm_hoe = true,
    shovel_lunarplant = true,
}
local FARM_3X3_SPACING = 4 / 3
local CONTROLLER_TILL_RADII = {0, 4, 8, 12, 16}
local CONTROLLER_TILL_POINT_TOLERANCE = 0.01
local CONTROLLER_TILL_ACTION_TIMEOUT = 8
local CONTROLLER_TILL_ACTION_ATTEMPTS = 2
local CONTROLLER_TILL_POLL_INTERVAL = 0.1

local controller_deploy_last_tap_time = 0
local controller_deploy_last_tap_prefab = nil
local controller_deploy_last_setting_time = 0
local controller_deploy_action_down = false
local CONTROLLER_DEPLOY_PREVIEW_MAX_MARKERS = 190
local CONTROLLER_DEPLOY_PREVIEW_PREFABS = {"reticuleaoe", "reticuleaoeping"}
local controller_deploy_preview =
{
    markers = {},
    plan = nil,
}
local RefreshControllerDeployPreview
local RefreshControllerTillPreview
local IsControllerDeployMoveInterrupted

local TILL_4X4_OFFSETS =
{
    {-1.99950, -1.99950}, {-0.66649, -1.99950}, {0.66651, -1.99950}, {1.99952, -1.99950},
    {-1.99950, -0.66649}, {-0.66649, -0.66649}, {0.66651, -0.66649}, {1.99952, -0.66649},
    {-1.99950, 0.66651}, {-0.66649, 0.66651}, {0.66651, 0.66651}, {1.99952, 0.66651},
    {-1.99950, 1.99952}, {-0.66649, 1.99952}, {0.66651, 1.99952}, {1.99952, 1.99952},
}

local TILL_4X4_ORDER =
{
    [0] = {1, 5, 9, 13, 2, 6, 10, 14, 3, 7, 11, 15, 4, 8, 12, 16},
    [45] = {1, 2, 5, 3, 6, 9, 4, 7, 10, 13, 8, 11, 14, 12, 15, 16},
    [90] = {4, 3, 2, 1, 8, 7, 6, 5, 12, 11, 10, 9, 16, 15, 14, 13},
    [135] = {4, 8, 3, 12, 7, 2, 16, 11, 6, 1, 15, 10, 5, 14, 9, 13},
    [180] = {16, 12, 8, 4, 15, 11, 7, 3, 14, 10, 6, 2, 13, 9, 5, 1},
    [225] = {16, 15, 12, 14, 11, 8, 13, 10, 7, 4, 9, 6, 3, 5, 2, 1},
    [270] = {13, 14, 15, 16, 9, 10, 11, 12, 5, 6, 7, 8, 1, 2, 3, 4},
    [315] = {13, 9, 14, 5, 10, 15, 1, 6, 11, 16, 2, 7, 12, 3, 8, 4},
}

local TILL_HEXAGON_OFFSETS =
{
    even =
    {
        {-1.5, -1.6}, {0.5, -1.6},
        {-0.5, -0.8}, {1.5, -0.8},
        {-1.5, 0}, {0.5, 0},
        {-0.5, 0.8}, {1.5, 0.8},
        {-1.5, 1.6}, {0.5, 1.6},
    },
    odd =
    {
        {-0.5, -1.6}, {1.5, -1.6},
        {-1.5, -0.8}, {0.5, -0.8},
        {-0.5, 0}, {1.5, 0},
        {-1.5, 0.8}, {0.5, 0.8},
        {-0.5, 1.6}, {1.5, 1.6},
    },
}

local TILL_HEXAGON_ORDER =
{
    even =
    {
        [0] = {1, 5, 9, 3, 7, 2, 6, 10, 4, 8},
        [45] = {1, 2, 3, 5, 4, 6, 7, 9, 8, 10},
        [90] = {2, 1, 4, 3, 6, 5, 8, 7, 10, 9},
        [135] = {4, 2, 8, 6, 3, 1, 10, 7, 5, 9},
        [180] = {8, 4, 10, 6, 2, 7, 3, 9, 5, 1},
        [225] = {10, 8, 9, 7, 6, 4, 5, 3, 2, 1},
        [270] = {9, 10, 7, 8, 5, 6, 3, 4, 1, 2},
        [315] = {9, 5, 7, 10, 1, 3, 6, 8, 2, 4},
    },
    odd =
    {
        [0] = {3, 7, 1, 5, 9, 4, 8, 2, 6, 10},
        [45] = {1, 3, 2, 4, 5, 7, 6, 8, 9, 10},
        [90] = {2, 1, 4, 3, 6, 5, 8, 7, 10, 9},
        [135] = {2, 6, 4, 1, 10, 8, 5, 3, 9, 7},
        [180] = {10, 6, 2, 8, 4, 9, 5, 1, 7, 3},
        [225] = {10, 9, 8, 6, 7, 5, 4, 2, 3, 1},
        [270] = {9, 10, 7, 8, 5, 6, 3, 4, 1, 2},
        [315] = {7, 9, 3, 5, 8, 10, 1, 4, 6, 2},
    },
}

local DEPLOY_SPACING_FALLBACKS =
{
    -- 仅作为兜底：优先使用游戏物品自身的 DeploySpacingRadius()。
    wall = 0.5,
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

local function IsWallOrFenceDeployItem(item)
    if ItemHasTag(item, "wallbuilder") or ItemHasTag(item, "fencebuilder") then
        return true
    end

    local stringlib = SafeRawGet(G, "string")
    return item ~= nil
        and item.prefab ~= nil
        and stringlib ~= nil
        and (stringlib.find(item.prefab, "wall", 1, true) ~= nil
            or stringlib.find(item.prefab, "fence", 1, true) ~= nil)
end

local function GetControllerDeploySize()
    return SETTINGS.Get("deploy_size")
end

local function GetControllerTillRadius()
    return SETTINGS.Get("till_radius")
end

local function GetControllerTillRangeText(radius)
    if radius == 0 then return Text("till_range_current_tile") end
    return Text("till_range_radius", {radius = radius})
end

local function ShiftSetting(key, options, step)
    local current = SETTINGS.Get(key)
    local index = 1
    for i, option in ipairs(options) do
        if (type(option) == "table" and option.key or option) == current then
            index = i
            break
        end
    end
    local next_option = options[(index - 1 + step) % #options + 1]
    SETTINGS.Set(key, type(next_option) == "table" and next_option.key or next_option)
end

local function IsControllerDeployActionControl(control)
    local names =
    {
        "CONTROL_ACTION",
        "CONTROL_CONTROLLER_ACTION",
        "CONTROL_ACCEPT",
        "CONTROL_MENU_ACCEPT",
    }

    for _, name in ipairs(names) do
        local value = SafeRawGet(G, name)
        if value ~= nil and control == value then
            return true
        end
    end

    return false
end

local function NoteControllerDeployControl(control, down)
    if not IsControllerDeployActionControl(control) then
        return false
    end

    controller_deploy_action_down = down == true

    if not controller_deploy_action_down
        and controller_deploy_preview ~= nil
        and controller_deploy_preview.plan ~= nil
        and controller_deploy_preview.plan.action_type ~= "till" then

        controller_deploy_preview.plan._deploy_released_after_preview = true
    end

    return true
end

local function GetControllerDeployMode()
    for _, mode in ipairs(CONTROLLER_DEPLOY_MODES) do
        if mode.key == SETTINGS.Get("deploy_mode") then return mode end
    end
    return CONTROLLER_DEPLOY_MODES[1]
end

local function GetControllerTillMode()
    for _, mode in ipairs(CONTROLLER_TILL_MODES) do
        if mode.key == SETTINGS.Get("till_mode") then return mode end
    end
    return CONTROLLER_TILL_MODES[1]
end

local function GetControllerDeployText()
    local size = GetControllerDeploySize()
    local mode = GetControllerDeployMode()

    if mode ~= nil and mode.key == "circle_triangular" then
        return Text("deploy_text_circle", {size = size, mode = mode.label})
    end

    if mode ~= nil and mode.key == "frontline" then
        return Text("deploy_text_line", {size = size, mode = mode.label})
    end

    return Text("deploy_text_grid", {size = size, mode = mode ~= nil and mode.label or ""})
end

local function GetControllerTillText()
    local mode = GetControllerTillMode()
    return mode ~= nil and mode.label or "3x3"
end

local function SayControllerDeploySetting(inst)
    SayByPlayer(inst, Text("setting_summary", {text = GetControllerDeployText()}))
end

local function SayControllerTillSetting(inst)
    SayByPlayer(inst, Text("till_setting_summary", {
        mode = GetControllerTillText(), range = GetControllerTillRangeText(GetControllerTillRadius()),
    }))
end

local function ShiftDeploySize(pc, step)
    local now = G.GetTime ~= nil and G.GetTime() or 0
    if now - controller_deploy_last_setting_time < CONTROLLER_DEPLOY_SETTING_COOLDOWN then
        return true
    end
    controller_deploy_last_setting_time = now

    ShiftSetting("deploy_size", CONTROLLER_DEPLOY_SIZES, step)

    SayControllerDeploySetting(pc ~= nil and pc.inst or nil)
    if controller_deploy_preview ~= nil
        and controller_deploy_preview.plan ~= nil
        and not controller_deploy_preview.executing
        and controller_deploy_preview.plan.action_type ~= "till"
        and RefreshControllerDeployPreview ~= nil then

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

    ShiftSetting("deploy_mode", CONTROLLER_DEPLOY_MODES, step)

    SayControllerDeploySetting(pc ~= nil and pc.inst or nil)
    if controller_deploy_preview ~= nil
        and controller_deploy_preview.plan ~= nil
        and not controller_deploy_preview.executing
        and controller_deploy_preview.plan.action_type ~= "till"
        and RefreshControllerDeployPreview ~= nil then

        RefreshControllerDeployPreview(pc, true)
    end
    return true
end

local function ShiftTillMode(pc, step)
    local now = G.GetTime ~= nil and G.GetTime() or 0
    if now - controller_deploy_last_setting_time < CONTROLLER_DEPLOY_SETTING_COOLDOWN then
        return true
    end
    controller_deploy_last_setting_time = now

    ShiftSetting("till_mode", CONTROLLER_TILL_MODES, step)

    SayControllerTillSetting(pc ~= nil and pc.inst or nil)
    if controller_deploy_preview ~= nil
        and controller_deploy_preview.plan ~= nil
        and not controller_deploy_preview.executing
        and controller_deploy_preview.plan.action_type == "till"
        and RefreshControllerTillPreview ~= nil then

        RefreshControllerTillPreview(pc, true)
    end
    return true
end

local function ShiftTillRadius(pc, step)
    local now = G.GetTime ~= nil and G.GetTime() or 0
    if now - controller_deploy_last_setting_time < CONTROLLER_DEPLOY_SETTING_COOLDOWN then
        return true
    end
    controller_deploy_last_setting_time = now

    ShiftSetting("till_radius", CONTROLLER_TILL_RADII, step)
    SayControllerTillSetting(pc ~= nil and pc.inst or nil)
    if controller_deploy_preview ~= nil
        and controller_deploy_preview.plan ~= nil
        and not controller_deploy_preview.executing
        and controller_deploy_preview.plan.action_type == "till"
        and RefreshControllerTillPreview ~= nil then
        RefreshControllerTillPreview(pc, true)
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

local function GetEquippedItemInHandFromController(pc, aq)
    if aq ~= nil and aq.GetEquippedItemInHand ~= nil then
        local item = aq:GetEquippedItemInHand()
        if item ~= nil then
            return item
        end
    end

    local inv = pc ~= nil and pc.inst ~= nil and pc.inst.replica ~= nil and pc.inst.replica.inventory or nil
    local equip_slots = SafeRawGet(G, "EQUIPSLOTS")
    if inv ~= nil and inv.GetEquippedItem ~= nil and equip_slots ~= nil then
        return inv:GetEquippedItem(equip_slots.HANDS)
    end

    return nil
end

local function IsTillTool(item)
    return item ~= nil and TILL_TOOL_PREFABS[item.prefab] == true
end

local function GetControllerDeploySpacing(item)
    if item == nil then
        return 1
    end

    if IsWallOrFenceDeployItem(item) then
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

local function RoundControllerGridSpacing(spacing)
    local nearest_half = math.floor(spacing * 2 + 0.5) / 2
    -- Avoid rounding a nominal half-unit value up because of floating point noise.
    if nearest_half > 0 and math.abs(spacing - nearest_half) < 0.0000001 then
        return nearest_half
    end
    return math.ceil(spacing * 2) / 2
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

local function GetRoundedCameraHeading()
    local heading = G.TheCamera ~= nil and G.TheCamera.heading or 0
    if heading == 360 then
        return 0
    elseif heading >= 0 and heading < 45 then
        return 0
    elseif heading >= 45 and heading < 90 then
        return 45
    elseif heading >= 90 and heading < 135 then
        return 90
    elseif heading >= 135 and heading < 180 then
        return 135
    elseif heading >= 180 and heading < 225 then
        return 180
    elseif heading >= 225 and heading < 270 then
        return 225
    elseif heading >= 270 and heading < 315 then
        return 270
    end

    return 315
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
            return G.Point(mathlib.floor(x * 2 + 0.5) / 2, 0, mathlib.floor(z * 2 + 0.5) / 2)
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

local function IsFarmSoilTileAtPoint(pos)
    if pos == nil
        or G.TheWorld == nil
        or G.TheWorld.Map == nil
        or G.TheWorld.Map.GetTileAtPoint == nil then

        return false
    end

    local x, y, z = pos:Get()
    local tile = G.TheWorld.Map:GetTileAtPoint(x, y or 0, z)
    local world_tiles = SafeRawGet(G, "WORLD_TILES")
    local ground = SafeRawGet(G, "GROUND")

    return (world_tiles ~= nil and tile == world_tiles.FARMING_SOIL)
        or (ground ~= nil and tile == ground.FARMING_SOIL)
end

local function IsPlayerOnFarmSoilTile(inst)
    if inst == nil or inst.GetPosition == nil then
        return false
    end

    return IsFarmSoilTileAtPoint(inst:GetPosition())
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

    -- 种植物使用原计划坐标；墙、地皮、陷阱等保留各自的部署逻辑。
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
    -- 但等待动作完成会 Sleep/yield，不能放进 WithGeometricSnapBypassed 的 pcall 中；
    -- 原版 Lua 会报 "attempt to yield across metamethod/C-call boundary"。
    local restore_geometric_bypass = BeginGeometricSnapBypass()
    local function RestoreGeometricBypass()
        if restore_geometric_bypass ~= nil then
            restore_geometric_bypass()
            restore_geometric_bypass = nil
        end
    end

    local active_item = nil
    if aq.GetActiveItem ~= nil then
        active_item = aq:GetActiveItem()
    end

    if active_item == nil and aq.GetNewActiveItem ~= nil and item.prefab ~= nil then
        active_item = aq:GetNewActiveItem(item.prefab)
    end

    if active_item == nil then
        RestoreGeometricBypass()
        return false
    end

    local inventoryitem = active_item.replica ~= nil and active_item.replica.inventoryitem or nil
    if inventoryitem == nil or inventoryitem.CanDeploy == nil or not inventoryitem:CanDeploy(pos, nil, inst) then
        RestoreGeometricBypass()
        return false, "blocked"
    end

    if G.BufferedAction == nil or G.ACTIONS == nil or G.ACTIONS.DEPLOY == nil then
        RestoreGeometricBypass()
        return false
    end

    local act = G.BufferedAction(inst, nil, G.ACTIONS.DEPLOY, active_item, pos)
    local playercontroller = inst.components ~= nil and inst.components.playercontroller or nil
    if playercontroller ~= nil and playercontroller.deployplacer ~= nil and playercontroller.deployplacer.Transform ~= nil then
        act.rotation = playercontroller.deployplacer.Transform:GetRotation()
    end

    -- 使用 LeftClick RPC 直接把 DEPLOY 发到指定坐标；发送后再等待，避免在绕过包装里 yield。
    if aq.SendAction ~= nil and aq.Wait ~= nil then
        aq:SendAction(act, false)
        RestoreGeometricBypass()
        aq:Wait(act.action)
    else
        aq:SendActionAndWait(act, false)
        RestoreGeometricBypass()
    end

    return true
end

local function TryDeployControllerItemAt(aq, inst, pos, item, no_snap, retry_blocked)
    local can_deploy, no_item = CanDeployControllerItemAt(aq, inst, pos, item, no_snap)
    if no_item then
        return false, true
    end

    if not can_deploy then
        return false, false
    end

    if no_snap then
        local sent, reason = DeployControllerItemNoSnap(aq, inst, pos, item)
        if not sent then
            return false, not (retry_blocked and reason == "blocked")
        end
    elseif not aq:DeployActiveItem(pos, item) then
        return false, true
    end

    if G.Sleep ~= nil then
        G.Sleep(aq.action_delay or 0.1)
    end

    return true, false
end

local function GetControllerPlantItemCount(item)
    if item == nil then return nil end
    if item.IsValid ~= nil and not item:IsValid() then return 0 end
    local stackable = item.replica ~= nil and item.replica.stackable or nil
    return stackable ~= nil and stackable.StackSize ~= nil and stackable:StackSize() or 1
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

local function MakeTileGridTillPositions(tile_center, cols, camera_heading)
    local positions = {}
    if tile_center == nil or cols == nil or cols <= 0 then
        return positions
    end

    if cols == 4 then
        local heading = camera_heading or GetRoundedCameraHeading()
        local order = TILL_4X4_ORDER[heading] or TILL_4X4_ORDER[0]

        for _, offset_index in ipairs(order) do
            local offset = TILL_4X4_OFFSETS[offset_index]
            if offset ~= nil then
                positions[#positions + 1] = G.Point(tile_center.x + offset[1], 0, tile_center.z + offset[2])
            end
        end

        return positions
    end

    local spacing = cols == 3 and FARM_3X3_SPACING or 1
    local start_x = tile_center.x - 2 + spacing * 0.5
    local start_z = tile_center.z - 2 + spacing * 0.5
    local index = 1

    for row = 1, cols do
        if row % 2 == 1 then
            for col = 1, cols do
                positions[index] = G.Point(start_x + (col - 1) * spacing, 0, start_z + (row - 1) * spacing)
                index = index + 1
            end
        else
            for col = cols, 1, -1 do
                positions[index] = G.Point(start_x + (col - 1) * spacing, 0, start_z + (row - 1) * spacing)
                index = index + 1
            end
        end
    end

    return positions
end

local function MakeTileTenTillPositions(tile_center, tile_y, camera_heading)
    local positions = {}
    if tile_center == nil then
        return positions
    end

    local parity = tile_y ~= nil and tile_y % 2 == 0 and "even" or "odd"
    local offsets = TILL_HEXAGON_OFFSETS[parity]
    local heading = camera_heading or GetRoundedCameraHeading()
    local order = TILL_HEXAGON_ORDER[parity][heading] or TILL_HEXAGON_ORDER[parity][0]

    for _, offset_index in ipairs(order) do
        local offset = offsets[offset_index]
        if offset ~= nil then
            positions[#positions + 1] = G.Point(tile_center.x + offset[1], 0, tile_center.z + offset[2])
        end
    end

    return positions
end

local function BuildControllerTillPlan(pc, tool)
    if pc == nil or pc.inst == nil or not IsTillTool(tool) then
        return nil
    end
    local center = GetPlayerTileCenter(pc.inst)
    if center == nil or not IsFarmSoilTileAtPoint(center) then
        return nil
    end
    local map = G.TheWorld.Map
    local tile_scale = SafeRawGet(G, "TILE_SCALE") or 4
    local radius = GetControllerTillRadius()
    local steps = math.ceil(radius / tile_scale)
    local tiles = {}
    -- This is a fixed circle around the first tile, including disconnected farms.
    for dx = -steps, steps do
        for dz = -steps, steps do
            local x, z = center.x + dx * tile_scale, center.z + dz * tile_scale
            if (x - center.x)^2 + (z - center.z)^2 <= radius * radius + 0.000001 then
                local point = G.Point(x, 0, z)
                if IsFarmSoilTileAtPoint(point) then
                    local tx, ty = map:GetTileCoordsAtPoint(x, 0, z)
                    tiles[#tiles + 1] = {center = point, tile_x = tx, tile_y = ty, positions = {}}
                end
            end
        end
    end
    table.sort(tiles, function(a, b)
        local da, db = GetPointDistSq(a.center, center), GetPointDistSq(b.center, center)
        if math.abs(da - db) > 0.000001 then return da < db end
        if a.center.x ~= b.center.x then return a.center.x < b.center.x end
        return a.center.z < b.center.z
    end)

    local mode_info = GetControllerTillMode()
    local mode = mode_info ~= nil and mode_info.key or "farm3x3"
    local heading = GetRoundedCameraHeading()
    local positions, buckets = {}, {}
    local tolerance = CONTROLLER_TILL_POINT_TOLERANCE
    local function add_unique(pos, tile)
        local bx, bz = math.floor(pos.x / tolerance), math.floor(pos.z / tolerance)
        for ix = bx - 1, bx + 1 do
            for iz = bz - 1, bz + 1 do
                for _, previous in ipairs(buckets[ix .. ":" .. iz] or {}) do
                    if GetPointDistSq(pos, previous) <= tolerance * tolerance then
                        return
                    end
                end
            end
        end
        local key = bx .. ":" .. bz
        buckets[key] = buckets[key] or {}
        buckets[key][#buckets[key] + 1] = pos
        positions[#positions + 1] = pos
        tile.positions[#tile.positions + 1] = pos
    end
    for _, tile in ipairs(tiles) do
        local points
        if mode == "farm4x4" then
            points = MakeTileGridTillPositions(tile.center, 4, heading)
        elseif mode == "tile10" then
            points = MakeTileTenTillPositions(tile.center, tile.tile_y, heading)
        else
            points = MakeTileGridTillPositions(tile.center, 3, heading)
        end
        for _, pos in ipairs(points) do add_unique(pos, tile) end
    end
    if not TableHasAnyValue(positions) then return nil end
    return
    {
        action_type = "till",
        tool_prefab = tool.prefab,
        till_mode_key = mode,
        till_mode_label = mode_info ~= nil and mode_info.label or mode,
        till_search_radius = radius,
        camera_heading = heading,
        center = center,
        tiles = tiles,
        positions = positions,
        created_time = G.GetTime ~= nil and G.GetTime() or 0,
    }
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
    local grid_mode = mode == "square" or mode == "frontline"
    local batch_planting = circle_mode and IsControllerBatchPlantingItem(active_item)
    local no_snap = batch_planting or (grid_mode and IsControllerBatchPlantingItem(active_item))
    local raw_spacing = GetControllerDeploySpacing(active_item)
    local spacing = circle_mode and raw_spacing * CONTROLLER_CIRCLE_SPACING_SAFE_FACTOR
        or (grid_mode and RoundControllerGridSpacing(raw_spacing) or raw_spacing)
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
        no_snap = no_snap,
        raw_spacing = raw_spacing,
        spacing = spacing,
        center = center,
        center_index = circle_mode and #positions or nil,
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
    local had_geo = IsGeometricBypassActive ~= nil and IsGeometricBypassActive()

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
    local had_geo = (IsGeometricBypassActive ~= nil and IsGeometricBypassActive())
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
    if ENABLE_DEPLOY_PREVIEW_CONFIRM and plan.action_type ~= "till" then
        plan._deploy_released_after_preview = false
    end

    local shown_count = 0
    local max_markers = CONTROLLER_DEPLOY_PREVIEW_MAX_MARKERS or 120
    local center_index = plan.center_index

    for i, pos in ipairs(plan.positions) do
        if i > max_markers then
            break
        end

        local marker = SpawnControllerPreviewMarker(pos, i, center_index ~= nil and i == center_index)
        if marker ~= nil then
            pos._aq_controller_preview_marker = marker
            controller_deploy_preview.markers[#controller_deploy_preview.markers + 1] = marker
            shown_count = shown_count + 1
        end
    end

    local msg
    if plan.action_type == "till" then
        msg = Text(ENABLE_DEPLOY_PREVIEW_CONFIRM and "till_preview_summary" or "till_preview_summary_auto", {
            prefix = refreshed and "预览：已刷新 " or "预览：",
            mode = plan.till_mode_label or "",
            tiles = plan.tiles ~= nil and #plan.tiles or 1,
            radius = plan.till_search_radius or GetControllerTillRadius(),
            range = GetControllerTillRangeText(plan.till_search_radius or GetControllerTillRadius()),
            combo = ALT_ACTION_COMBO,
            total = #plan.positions,
            shown = #plan.positions > max_markers and (" 显示=" .. tostring(shown_count)) or "",
        })
    else
        msg = Text(ENABLE_DEPLOY_PREVIEW_CONFIRM and "deploy_preview_summary" or "deploy_preview_summary_auto", {
            prefix = refreshed and "批量预览：已刷新 " or "批量预览：",
            mode = plan.mode_label,
            total = #plan.positions,
            circle = plan.circle_mode and "（中心算第1圈）" or "",
            shown = #plan.positions > max_markers and (" 显示=" .. tostring(shown_count)) or "",
        })
    end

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

local function ControllerDeployPreviewCanConfirm(plan)
    if not ENABLE_DEPLOY_PREVIEW_CONFIRM then
        return true
    end

    if plan == nil or plan.action_type == "till" then
        return true
    end

    return plan._deploy_released_after_preview == true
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

RefreshControllerTillPreview = function(pc, refreshed)
    local inst = pc ~= nil and pc.inst or nil
    local aq = inst ~= nil and inst.components ~= nil and inst.components.actionqueuer or nil
    local tool = GetEquippedItemInHandFromController(pc, aq)

    if not IsTillTool(tool) then
        ClearControllerDeployPreview(inst, true)
        SayControllerTip(inst, "deploy_preview_cancel_item", Text("deploy_preview_cancel_item"), 0.8)
        return true
    end

    local plan = BuildControllerTillPlan(pc, tool)
    if plan == nil then
        ClearControllerDeployPreview(inst, true)
        SayControllerTip(inst, "deploy_preview_cancel_empty", Text("deploy_preview_cancel_empty"), 0.8)
        return true
    end

    return ShowControllerDeployPreview(pc, tool, plan, refreshed)
end

local function HasExistingSoilAtPoint(pos)
    if pos == nil or G.TheSim == nil then
        return false
    end

    for _, ent in pairs(G.TheSim:FindEntities(pos.x, 0, pos.z, CONTROLLER_TILL_POINT_TOLERANCE, {"soil"})) do
        if ent ~= nil and ent.HasTag ~= nil and not ent:HasTag("NOCLICK") then
            return true
        end
    end

    return false
end

local function GetCurrentTillTool(aq, pc, prefab)
    local tool = GetEquippedItemInHandFromController(pc, aq)
    if IsTillTool(tool) then
        return tool
    end

    if aq ~= nil and aq.GetNewEquippedItemInHand ~= nil and prefab ~= nil then
        tool = aq:GetNewEquippedItemInHand(prefab)
        if IsTillTool(tool) then
            return tool
        end
    end

    return nil
end

local function ControllerTillStopReason(aq, pc, inst, task)
    if inst == nil or not inst:IsValid() or inst:HasTag("playerghost") or inst:HasTag("dead") then
        return Text("till_stop_player")
    end
    if task ~= nil and aq.action_thread ~= task then
        return Text("action_cancel")
    end
    if IsControllerDeployMoveInterrupted(pc) then
        return Text("action_cancel_by_move")
    end
end

local function StopControllerTillMotion(pc, inst)
    if inst.ClearBufferedAction ~= nil then inst:ClearBufferedAction() end
    if pc.locomotor ~= nil and pc.locomotor.Stop ~= nil then pc.locomotor:Stop() end
    if pc.RemoteStopWalking ~= nil then pc:RemoteStopWalking() end
end

local function TryTillControllerAt(aq, pc, inst, pos, tool_prefab)
    if aq == nil or pc == nil or inst == nil or pos == nil then
        return false, true, Text("till_stop_player")
    end
    local task = aq.action_thread
    local map = G.TheWorld ~= nil and G.TheWorld.Map or nil
    if map == nil or map.CanTillSoilAtPoint == nil then
        return false, true, Text("till_stop_api")
    end
    if HasExistingSoilAtPoint(pos) then return false, false end
    local x, y, z = pos:Get()
    for attempt = 1, CONTROLLER_TILL_ACTION_ATTEMPTS do
        local reason = ControllerTillStopReason(aq, pc, inst, task)
        if reason ~= nil then return false, true, reason end
        if HasExistingSoilAtPoint(pos) then return true, false end
        if not IsFarmSoilTileAtPoint(pos) or not map:CanTillSoilAtPoint(x, y, z) then
            return false, false
        end
        local tool = GetCurrentTillTool(aq, pc, tool_prefab)
        if not IsTillTool(tool) then return false, true, Text("till_stop_tool") end
        if G.BufferedAction == nil or G.ACTIONS == nil or G.ACTIONS.TILL == nil or aq.SendAction == nil then
            return false, true, Text("till_stop_api")
        end
        local act = G.BufferedAction(inst, nil, G.ACTIONS.TILL, tool, pos)
        local request_active = true
        -- Use our bounded confirmation wait; RB3's generic wait can stall the whole job.
        aq:SendAction(act, true)
        local preview_cb = act.preview_cb
        if preview_cb ~= nil then
            act.preview_cb = function(...)
                if request_active and ControllerTillStopReason(aq, pc, inst, task) == nil then
                    return preview_cb(...)
                end
            end
        end
        local elapsed = 0
        local start = G.GetTime ~= nil and G.GetTime() or nil
        while elapsed <= CONTROLLER_TILL_ACTION_TIMEOUT do
            reason = ControllerTillStopReason(aq, pc, inst, task)
            if reason ~= nil then
                request_active = false
                return false, true, reason
            end
            if HasExistingSoilAtPoint(pos) then
                request_active = false
                -- Let the successful action finish before sending another one.
                local settling = 0
                while pc.IsDoingOrWorking ~= nil and pc:IsDoingOrWorking() and settling < 2 do
                    reason = ControllerTillStopReason(aq, pc, inst, task)
                    if reason ~= nil then return true, true, reason end
                    if G.Sleep == nil then break end
                    G.Sleep(CONTROLLER_TILL_POLL_INTERVAL)
                    settling = settling + CONTROLLER_TILL_POLL_INTERVAL
                end
                return true, false
            end
            if G.Sleep == nil then break end
            G.Sleep(CONTROLLER_TILL_POLL_INTERVAL)
            elapsed = start ~= nil and G.GetTime() - start or elapsed + CONTROLLER_TILL_POLL_INTERVAL
        end
        request_active = false
        StopControllerTillMotion(pc, inst)
    end
    return false, false, "timeout"
end

local function ControllerTillPreviewMatches(tool)
    local plan = controller_deploy_preview ~= nil and controller_deploy_preview.plan or nil
    if plan == nil or plan.action_type ~= "till" or not IsTillTool(tool) then
        return false
    end

    return plan.tool_prefab == tool.prefab
        and plan.till_mode_key == (GetControllerTillMode().key)
        and plan.till_search_radius == GetControllerTillRadius()
end

local function DoControllerTill(pc, tool, till_plan)
    if pc == nil or pc.inst == nil then return false end
    local inst = pc.inst
    local aq = inst.components ~= nil and inst.components.actionqueuer or nil
    if aq == nil then return false end
    if aq.action_thread ~= nil then
        SayControllerTip(inst, "deploy_queue_busy", Text("deploy_queue_busy"), 1.0)
        return true
    end
    local plan = till_plan or BuildControllerTillPlan(pc, tool)
    if plan == nil or not TableHasAnyValue(plan.positions) then return false end
    local tiles = plan.tiles or {{center = plan.center, positions = plan.positions}}
    local total = #plan.positions
    SayControllerTip(inst, "till_prepare", Text("till_prepare", {
        mode = plan.till_mode_label, total = total, tiles = #tiles,
    }), 0.5)
    aq._controller_deploy_thread_active = true
    return G.AQ_CONTROLLER_ACTION_QUEUE.StartJob(aq, function()
        local task = aq.action_thread
        if inst.ClearBufferedAction ~= nil then inst:ClearBufferedAction() end
        local tilled_count, skipped_count, failed_count, tiles_done = 0, 0, 0, 0
        local stop_reason = nil
        local visited = {}
        aq._controller_geometric_restore = BeginGeometricSnapBypass()
        SayControllerTip(inst, "till_begin", Text("till_begin", {total = total, tiles = #tiles}), 0.5)
        while tiles_done < #tiles do
            stop_reason = ControllerTillStopReason(aq, pc, inst, task)
            if stop_reason ~= nil then break end
            local tile, tile_index
            if tiles_done == 0 then
                tile, tile_index = tiles[1], 1
            else
                local nearest
                local current = inst:GetPosition()
                for i, candidate in ipairs(tiles) do
                    if not visited[i] then
                        local distance = GetPointDistSq(candidate.center, current)
                        if nearest == nil or distance < nearest then
                            tile, tile_index, nearest = candidate, i, distance
                        end
                    end
                end
            end
            if tile == nil then break end
            visited[tile_index] = true
            local tile_tilled = 0
            local skip_remaining = not IsFarmSoilTileAtPoint(tile.center)
            for _, pos in ipairs(tile.positions) do
                stop_reason = ControllerTillStopReason(aq, pc, inst, task)
                if stop_reason ~= nil then break end
                local tilled, stop_queue, reason
                if not skip_remaining then
                    tilled, stop_queue, reason = TryTillControllerAt(aq, pc, inst, pos, plan.tool_prefab)
                end
                if tilled then
                    tilled_count, tile_tilled = tilled_count + 1, tile_tilled + 1
                else
                    skipped_count = skipped_count + 1
                end
                RemoveControllerPreviewMarkerForPos(pos)
                if stop_queue then
                    stop_reason = reason or Text("till_stop_tool")
                    break
                end
                if reason == "timeout" then
                    failed_count = failed_count + 1
                    if tile_tilled == 0 then
                        skip_remaining = true
                        SayControllerTip(inst, "till_tile_timeout", Text("till_tile_timeout"), 0.5)
                    end
                end
                if ShouldSayCountProgress(tilled_count + skipped_count, total) then
                    SayControllerTip(inst, "till_count_progress", Text("till_progress", {
                        done = tilled_count, skipped = skipped_count, total = total,
                        tiles_done = tiles_done, tiles = #tiles,
                    }), 0.25)
                end
                if G.Sleep ~= nil then G.Sleep(aq.action_delay or 0.1) end
            end
            if stop_reason ~= nil then break end
            tiles_done = tiles_done + 1
            SayControllerTip(inst, "till_tile_progress", Text("till_tile_progress", {
                done = tiles_done, total = #tiles, tilled = tilled_count, skipped = skipped_count,
            }), 0)
        end
        if stop_reason ~= nil then
            SayByPlayer(inst, Text("till_stop", {reason = stop_reason}))
        else
            SayByPlayer(inst, Text("till_done", {
                sent = tilled_count, skipped = skipped_count, failed = failed_count, tiles = tiles_done,
            }))
        end
        RestoreControllerGeometricBypass(aq)
        ClearControllerDeployPreview(inst, true)
        aq._controller_deploy_thread_active = false
    end, CONTROLLER_DEPLOY_THREAD_ID)
end

local function TryControllerTill(pc)
    if not ENABLE_CONTROLLER_DEPLOY then
        return false
    end

    if pc == nil or pc.inst == nil or not IsBatchAltModifierPressed() then
        return false
    end

    if pc.IsAOETargeting ~= nil and pc:IsAOETargeting() then
        return false
    end

    local inst = pc.inst
    local aq = inst.components ~= nil and inst.components.actionqueuer or nil
    if aq == nil then
        return false
    end

    local tool = GetEquippedItemInHandFromController(pc, aq)
    if not IsTillTool(tool) then
        return false
    end

    if not IsPlayerOnFarmSoilTile(inst) then
        return false
    end

    if aq.action_thread ~= nil then
        return false
    end

    if ENABLE_DEPLOY_PREVIEW_CONFIRM and ControllerTillPreviewMatches(tool) then
        local plan = controller_deploy_preview.plan
        controller_deploy_preview.executing = true
        SayControllerTip(inst, "till_confirm", Text("till_preview_confirm"), 0.5)
        return DoControllerTill(pc, tool, plan)
    end

    local plan = BuildControllerTillPlan(pc, tool)
    if plan == nil then
        SayControllerTip(inst, "till_preview_failed", Text("till_preview_failed"), 1.0)
        return true
    end

    ShowControllerDeployPreview(pc, tool, plan, false)
    if not ENABLE_DEPLOY_PREVIEW_CONFIRM then
        controller_deploy_preview.executing = true
        return DoControllerTill(pc, tool, plan)
    end

    return true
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


function IsControllerDeployMoveInterrupted(pc)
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
    local no_snap = plan.no_snap or batch_planting
    local grid_planting = (mode == "square" or mode == "frontline") and no_snap
    local replant = circle_mode or grid_planting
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
    local started = G.AQ_CONTROLLER_ACTION_QUEUE.StartJob(aq, function()
        if inst.ClearBufferedAction ~= nil then
            inst:ClearBufferedAction()
        end

        local restore_geometric_bypass = nil
        local deployed_count = 0
        local failed_count = 0
        local stop_reason = nil
        local completed_positions = {}
        local counted_positions = {}

        local function TryPlannedDeploy(pos)
            if grid_planting and completed_positions[pos] then return false, false end
            local previous_item = grid_planting and aq.GetActiveItem ~= nil and aq:GetActiveItem() or nil
            local previous_count = GetControllerPlantItemCount(previous_item)
            local deployed, stop_queue = TryDeployControllerItemAt(aq, inst, pos, active_item, no_snap, grid_planting)
            if grid_planting and deployed then
                local remaining = GetControllerPlantItemCount(previous_item)
                if previous_count ~= nil and remaining ~= nil and remaining < previous_count then
                    completed_positions[pos] = true
                else
                    -- An issued action can fail silently. Keep a still-empty point in
                    -- the retry set; occupied points are checked again during sweeps.
                    local can_deploy = CanDeployControllerItemAt(aq, inst, pos, active_item, no_snap)
                    if can_deploy then return false, false end
                end
            end
            return deployed, stop_queue
        end

        local function CountDeployed(pos)
            if not grid_planting or not counted_positions[pos] then
                deployed_count = deployed_count + 1
                counted_positions[pos] = true
            end
        end

        if batch_planting then
            SayByPlayer(inst, Text("plant_stage_prepare"))
            SayByPlayer(inst, Text("plant_stage_points", {total = #positions, spacing = spacing}))
        end

        -- Keep snapping bypassed through delayed movement/preview callbacks as well as
        -- CanDeploy and SendAction. Circle-only initial routing remains separate.
        if no_snap then
            restore_geometric_bypass = BeginGeometricSnapBypass()
            aq._controller_geometric_restore = restore_geometric_bypass
            if batch_planting then
                if restore_geometric_bypass ~= nil then
                    SayByPlayer(inst, Text("plant_stage_geo_on"))
                elseif not ENABLE_GEOMETRIC_BYPASS then
                    SayByPlayer(inst, Text("plant_stage_geo_disabled"))
                else
                    SayByPlayer(inst, Text("plant_stage_geo_off"))
                end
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

            local deployed, stop_queue = TryPlannedDeploy(pos)
            if stop_queue then
                stop_reason = "物品不足或动作失败，队列停止"
                break
            end

            if deployed then
                CountDeployed(pos)
                if ShouldSayCountProgress(deployed_count, #positions) then
                    SayControllerTip(inst, "deploy_count_progress", Text("deploy_progress", {prefix = batch_planting and "批量种植：" or "批量放置：", done = deployed_count, total = #positions}), 0.25)
                end
                RemoveControllerPreviewMarkerForPos(pos)
            elseif replant then
                retry_positions[#retry_positions + 1] = pos
                failed_count = failed_count + 1
            else
                -- 非种植物保持原部署流程。
            end
        end

        if batch_planting then
            SayByPlayer(inst, Text("plant_stage_main_done", {done = deployed_count, retry = #retry_positions}))
        end

        if replant and (not grid_planting or stop_reason == nil) then
            -- 第一阶段：只重试第一轮明确失败的点位，解决玩家站位/网络延迟造成的临时失败。
            for retry = 1, 2 do
                if not TableHasAnyValue(retry_positions) then
                    break
                end

                if batch_planting then
                    SayByPlayer(inst, Text("plant_stage_retry", {round = retry, left = #retry_positions}))
                elseif grid_planting then
                    SayControllerTip(inst, "deploy_retry_begin", Text("deploy_progress_retry", {done = deployed_count, total = #positions}), 0.25)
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

                    local deployed, stop_queue = TryPlannedDeploy(pos)
                    if stop_queue then
                        next_retry_positions = {}
                        stop_reason = "物品不足或动作失败，队列停止"
                        break
                    end

                    if deployed then
                        CountDeployed(pos)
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
                    elseif grid_planting then
                        SayControllerTip(inst, "deploy_sweep_begin", Text("deploy_progress_sweep", {done = deployed_count, total = #positions}), 0.25)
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

                        local can_deploy, no_item = false, false
                        if not grid_planting or not completed_positions[pos] then
                            can_deploy, no_item = CanDeployControllerItemAt(aq, inst, pos, active_item, no_snap)
                        end
                        if no_item then
                            any_deployed = false
                            stop_reason = "物品不足，补扫停止"
                            break
                        end

                        if can_deploy then
                            local deployed, stop_queue = TryPlannedDeploy(pos)
                            if stop_queue then
                                any_deployed = false
                                stop_reason = "动作失败，补扫停止"
                                break
                            end

                            if deployed then
                                any_deployed = true
                                CountDeployed(pos)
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

                    if stop_reason ~= nil or (not any_deployed and (not grid_planting or deployed_count >= #positions)) then
                        break
                    end
                end
            end

            if grid_planting then
                if sweep_deployed_count > 0 then
                    SayByPlayer(inst, Text("plant_stage_sweep_total", {count = sweep_deployed_count}))
                end
                local remaining = math.max(#positions - deployed_count, 0)
                if remaining > 0 and stop_reason == nil then
                    SayByPlayer(inst, Text("plant_stage_left", {left = remaining}))
                end
            elseif sweep_deployed_count > 0 then
                SayByPlayer(inst, Text("plant_stage_sweep_total", {count = sweep_deployed_count}))
            elseif TableHasAnyValue(retry_positions) then
                -- 这里的剩余未种通常是真正被障碍物/地形/已占用物挡住的点。
                SayByPlayer(inst, Text("plant_stage_left", {left = #retry_positions}))
            end
        end

        if grid_planting then
            failed_count = math.max(#positions - deployed_count, 0)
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
    end, CONTROLLER_DEPLOY_THREAD_ID)

    return started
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

    -- 开启二次确认时，第一次左肩键+A显示预览；第二次左肩键+A确认执行。
    -- 关闭二次确认时，只显示不带确认文案的预览，然后立即执行。
    if ENABLE_DEPLOY_PREVIEW_CONFIRM and ControllerDeployPreviewMatches(active_item) then
        local plan = controller_deploy_preview.plan
        if not ControllerDeployPreviewCanConfirm(plan) then
            return true
        end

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
    if not ENABLE_DEPLOY_PREVIEW_CONFIRM then
        controller_deploy_preview.executing = true
        controller_deploy_last_tap_time = 0
        controller_deploy_last_tap_prefab = nil
        return DoControllerDeploy(pc, active_item, plan)
    end
    return true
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

    local inst = pc.inst
    local aq = inst.components ~= nil and inst.components.actionqueuer or nil
    local equipped_item = GetEquippedItemInHandFromController(pc, aq)

    -- 手持锄头时，左肩键+上切换耕地模式，不再切换普通放置阵列模式。
    if IsActualLeftShoulderPressed() and IsTillTool(equipped_item) then
        return ShiftTillMode(pc, 1)
    end

    -- 手持锄头且站在农田上时，RB+上切换耕地范围；种植大小独立保留。
    if IsActualRightShoulderPressed() then
        if IsTillTool(equipped_item) and IsPlayerOnFarmSoilTile(inst) then
            return ShiftTillRadius(pc, 1)
        end
        return ShiftDeploySize(pc, 1)
    end

    -- 物理左肩键 L/LB + 上：阵列模式在“方形 / 直线 / 圆形密铺”之间循环。
    if IsActualLeftShoulderPressed() then
        return ShiftDeployMode(pc, 1)
    end

    return false
end


return
{
    TryDeploy = TryControllerDeploy,
    TryTill = TryControllerTill,
    TrySettingControl = TryControllerDeploySettingControl,
    NoteControl = NoteControllerDeployControl,
    StopPreviewAndRestore = StopControllerDeployPreviewAndRestore,
    ClearPreview = ClearControllerDeployPreview,
    ForceStopActionQueue = ForceStopControllerActionQueue,
    ClearActionSelection = ClearControllerActionSelection,
    GetActiveItem = GetActiveItemFromController,
    IsDeployableActiveItem = IsDeployableActiveItem,
    IsFertilizerActiveItem = IsFertilizerActiveItem,
    GetControllerFacingVectors = GetControllerFacingVectors,
    HasPreview = function()
        return controller_deploy_preview ~= nil and controller_deploy_preview.plan ~= nil
    end,
    IsExecuting = function()
        return controller_deploy_preview ~= nil and controller_deploy_preview.executing == true
    end,
}
end

return MakeControllerDeploy
