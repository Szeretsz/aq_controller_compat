local G = GLOBAL

local TRIGGER_BUTTON = GetModConfigData("trigger_button") or "both"
local ALT_ACTION_BUTTON = GetModConfigData("alt_action_button") == "lb" and "lb" or "rb"
local CONTROLLER_PRESET_CONFIG = "switch_tested"

local function IsConfigEnabled(value)
    return value == true or value == "true" or value == 1 or value == "1"
end

local function IsConfigEnabledDefaultTrue(value)
    if value == nil then
        return true
    end
    return IsConfigEnabled(value)
end

local ENABLE_CONTROLLER_ACTION_QUEUE = IsConfigEnabledDefaultTrue(GetModConfigData("enable_controller_action_queue"))
local ENABLE_CONTROLLER_DEPLOY = IsConfigEnabledDefaultTrue(GetModConfigData("enable_controller_deploy"))
local ENABLE_DEPLOY_PREVIEW_CONFIRM = IsConfigEnabledDefaultTrue(GetModConfigData("enable_deploy_preview_confirm"))
local ENABLE_BATCH_CRAFT = IsConfigEnabledDefaultTrue(GetModConfigData("enable_batch_craft"))
local ENABLE_ANNOUNCE = IsConfigEnabledDefaultTrue(GetModConfigData("enable_announce"))
local ENABLE_GEOMETRIC_BYPASS = IsConfigEnabledDefaultTrue(GetModConfigData("enable_geometric_bypass"))
local ENABLE_TARGET_CYCLE = IsConfigEnabledDefaultTrue(GetModConfigData("enable_target_cycle"))
local REMEMBER_ARRAY_SETTINGS = IsConfigEnabledDefaultTrue(GetModConfigData("remember_array_settings"))

local CONTROLLER_SETTINGS = require("controller_settings")({
    G = G,
    REMEMBER = REMEMBER_ARRAY_SETTINGS,
    INITIAL_TILL_RADIUS = GetModConfigData("till_search_radius"),
})

local function IsControllerButtonDebugEnabled()
    return IsConfigEnabled(GetModConfigData("controller_button_debug"))
end

local COMMON = require("common")({
    G = G,
    CONTROLLER_PRESET_CONFIG = CONTROLLER_PRESET_CONFIG,
    ENABLE_GEOMETRIC_BYPASS = ENABLE_GEOMETRIC_BYPASS,
    ALT_ACTION_BUTTON = ALT_ACTION_BUTTON,
})

local UNSELECTABLE_TAGS = COMMON.UNSELECTABLE_TAGS
local ANNOUNCE_SKIP_TAGS = COMMON.ANNOUNCE_SKIP_TAGS
local TALL_TREE_PREFABS = COMMON.TALL_TREE_PREFABS
local Text = COMMON.Text
local TableHasAnyValue = COMMON.TableHasAnyValue
local IsValidEntity = COMMON.IsValidEntity
local SafeRawGet = COMMON.SafeRawGet
local SafePCall = COMMON.SafePCall
local GetPresetControls = COMMON.GetPresetControls
local ForceRestoreGeometricSnapBypass = COMMON.ForceRestoreGeometricSnapBypass
local BeginGeometricSnapBypass = COMMON.BeginGeometricSnapBypass
local RestoreControllerGeometricBypass = COMMON.RestoreControllerGeometricBypass
local WithGeometricSnapBypassed = COMMON.WithGeometricSnapBypassed
local IsGeometricBypassActive = COMMON.IsGeometricBypassActive
local IsActualLeftShoulderPressed = COMMON.IsActualLeftShoulderPressed
local IsActualRightShoulderPressed = COMMON.IsActualRightShoulderPressed
local IsBatchAltModifierPressed = COMMON.IsBatchAltModifierPressed
local IsControllerBuildControl = COMMON.IsControllerBuildControl
local IsControllerCraftingMenuOpen = COMMON.IsControllerCraftingMenuOpen
local IsControllerInspectControl = COMMON.IsControllerInspectControl
local IsControllerDPadUpControl = COMMON.IsControllerDPadUpControl
local IsControllerMoveControl = COMMON.IsControllerMoveControl
local NoteControllerActivity = COMMON.NoteControllerActivity
local NoteControllerControl = COMMON.NoteControllerControl
local IsControllerActive = COMMON.IsControllerActive
local IsCurrentAnim = COMMON.IsCurrentAnim
local SayByPlayer = COMMON.SayByPlayer
local SayControllerTip = COMMON.SayControllerTip
local CountTableValues = COMMON.CountTableValues
local GetActionDisplayText = COMMON.GetActionDisplayText
local ShouldSayCountProgress = COMMON.ShouldSayCountProgress
local FormatActionQueueProgress = COMMON.FormatActionQueueProgress
local SayActionQueueProgress = COMMON.SayActionQueueProgress
local AdvanceActionQueueProgress = COMMON.AdvanceActionQueueProgress

G.AQ_CONTROLLER_BATCH_CRAFT = require("batch_craft")({
    G = G,
    ENABLE_BATCH_CRAFT = ENABLE_BATCH_CRAFT,
    SafeRawGet = SafeRawGet,
    SafePCall = SafePCall,
    IsValidEntity = IsValidEntity,
    UNSELECTABLE_TAGS = UNSELECTABLE_TAGS,
    Text = Text,
    SayByPlayer = SayByPlayer,
    SayControllerTip = SayControllerTip,
    IsControllerCraftingMenuOpen = IsControllerCraftingMenuOpen,
    IsControllerBuildControl = IsControllerBuildControl,
    IsActualRightShoulderPressed = IsActualRightShoulderPressed,
    IsControllerActive = IsControllerActive,
})

-- Controller auto cooking: isolated from modmain to keep the main chunk below Lua 5.1 local limits.
G.AQ_CONTROLLER_AUTO_COOKING = require("auto_cooking")({
    G = G,
    AUTO_COOKING_RANGE = GetModConfigData("auto_cooking_range"),
    SafeRawGet = SafeRawGet,
    SafePCall = SafePCall,
    IsValidEntity = IsValidEntity,
    Text = Text,
    SayControllerTip = SayControllerTip,
    IsControllerBuildControl = IsControllerBuildControl,
    IsActualRightShoulderPressed = IsActualRightShoulderPressed,
    IsControllerActive = IsControllerActive,
})



G.AQ_CONTROLLER_DEPLOY = require("deploy")({
    G = G,
    SETTINGS = CONTROLLER_SETTINGS,
    IsBatchAltModifierPressed = IsBatchAltModifierPressed,
    ALT_ACTION_BUTTON = ALT_ACTION_BUTTON,
    ENABLE_CONTROLLER_DEPLOY = ENABLE_CONTROLLER_DEPLOY,
    ENABLE_DEPLOY_PREVIEW_CONFIRM = ENABLE_DEPLOY_PREVIEW_CONFIRM,
    ENABLE_GEOMETRIC_BYPASS = ENABLE_GEOMETRIC_BYPASS,
    SafeRawGet = SafeRawGet,
    SafePCall = SafePCall,
    Text = Text,
    SayByPlayer = SayByPlayer,
    SayControllerTip = SayControllerTip,
    TableHasAnyValue = TableHasAnyValue,
    ShouldSayCountProgress = ShouldSayCountProgress,
    GetPresetControls = GetPresetControls,
    IsActualLeftShoulderPressed = IsActualLeftShoulderPressed,
    IsActualRightShoulderPressed = IsActualRightShoulderPressed,
    WithGeometricSnapBypassed = WithGeometricSnapBypassed,
    BeginGeometricSnapBypass = BeginGeometricSnapBypass,
    RestoreControllerGeometricBypass = RestoreControllerGeometricBypass,
    ForceRestoreGeometricSnapBypass = ForceRestoreGeometricSnapBypass,
    IsGeometricBypassActive = IsGeometricBypassActive,
    IsControllerActive = IsControllerActive,
})

G.AQ_CONTROLLER_ANNOUNCE = require("announce")({
    G = G,
    ENABLE_ANNOUNCE = ENABLE_ANNOUNCE,
    ANNOUNCE_SKIP_TAGS = ANNOUNCE_SKIP_TAGS,
    SafeRawGet = SafeRawGet,
    SafePCall = SafePCall,
    SayByPlayer = SayByPlayer,
    SayControllerTip = SayControllerTip,
    Text = Text,
    IsControllerInspectControl = IsControllerInspectControl,
    IsControllerCraftingMenuOpen = IsControllerCraftingMenuOpen,
    IsControllerActive = IsControllerActive,
    GetControllerFacingVectors = G.AQ_CONTROLLER_DEPLOY.GetControllerFacingVectors,
})
G.AQ_CONTROLLER_ACTION_QUEUE = require("action_queue")({
    G = G,
    IsBatchAltModifierPressed = IsBatchAltModifierPressed,
    ENABLE_CONTROLLER_ACTION_QUEUE = ENABLE_CONTROLLER_ACTION_QUEUE,
    ENABLE_CONTROLLER_DEPLOY = ENABLE_CONTROLLER_DEPLOY,
    UNSELECTABLE_TAGS = UNSELECTABLE_TAGS,
    TALL_TREE_PREFABS = TALL_TREE_PREFABS,
    SafeRawGet = SafeRawGet,
    IsValidEntity = IsValidEntity,
    IsCurrentAnim = IsCurrentAnim,
    TableHasAnyValue = TableHasAnyValue,
    CountTableValues = CountTableValues,
    GetActionDisplayText = GetActionDisplayText,
    Text = Text,
    SayByPlayer = SayByPlayer,
    SayControllerTip = SayControllerTip,
    FormatActionQueueProgress = FormatActionQueueProgress,
    SayActionQueueProgress = SayActionQueueProgress,
    AdvanceActionQueueProgress = AdvanceActionQueueProgress,
    RestoreControllerGeometricBypass = RestoreControllerGeometricBypass,
    ForceRestoreGeometricSnapBypass = ForceRestoreGeometricSnapBypass,
    IsActualLeftShoulderPressed = IsActualLeftShoulderPressed,
    IsGeometricBypassActive = IsGeometricBypassActive,
    IsControllerActive = IsControllerActive,
})
G.AQ_CONTROLLER_BUTTON_DEBUG = require("button_debug")({
    G = G,
    IsControllerButtonDebugEnabled = IsControllerButtonDebugEnabled,
    SafeRawGet = SafeRawGet,
    SafePCall = SafePCall,
    SayByPlayer = SayByPlayer,
    Text = Text,
})
G.AQ_CONTROLLER_TARGET_CYCLE = ENABLE_TARGET_CYCLE and require("target_cycle")({
    G = G,
    SafeRawGet = SafeRawGet,
    SafePCall = SafePCall,
    IsValidEntity = IsValidEntity,
    IsActualRightShoulderPressed = IsActualRightShoulderPressed,
    IsControllerCraftingMenuOpen = IsControllerCraftingMenuOpen,
    IsControllerActive = IsControllerActive,
}) or nil
G.AQ_CONTROLLER_PATCH = require("controller_patch")({
    G = G,
    TRIGGER_BUTTON = TRIGGER_BUTTON,
    ENABLE_BATCH_CRAFT = ENABLE_BATCH_CRAFT,
    Text = Text,
    SafeRawGet = SafeRawGet,
    GetPresetControls = GetPresetControls,
    IsControllerMoveControl = IsControllerMoveControl,
    IsControllerInspectControl = IsControllerInspectControl,
    IsControllerDPadUpControl = IsControllerDPadUpControl,
    IsActualLeftShoulderPressed = IsActualLeftShoulderPressed,
    IsActualRightShoulderPressed = IsActualRightShoulderPressed,
    NoteControllerControl = NoteControllerControl,
    IsControllerActive = IsControllerActive,
    AddPlayerPostInit = AddPlayerPostInit,
    AddClassPostConstruct = AddClassPostConstruct,
})
