local function MakeControllerSettings(deps)
local G = deps.G
local remember = deps.REMEMBER ~= false
local storage_key = "aq_controller_compat_array_settings"
local allowed =
{
    deploy_size = {2, 3, 4, 5, 6, 7, 8},
    deploy_mode = {"square", "frontline", "circle_triangular"},
    till_mode = {"farm3x3", "farm4x4", "tile10"},
    till_radius = {0, 4, 8, 12, 16},
}

local function IsAllowed(key, value)
    for _, candidate in ipairs(allowed[key] or {}) do
        if candidate == value then return true end
    end
    return false
end

local initial_radius = IsAllowed("till_radius", deps.INITIAL_TILL_RADIUS) and deps.INITIAL_TILL_RADIUS or 16
local values = {deploy_size = 2, deploy_mode = "square", till_mode = "farm3x3", till_radius = initial_radius}
local touched = {}
local loaded, dirty, writing = false, false, false
local json = G.json
if remember and json == nil then
    local ok, result = pcall(require, "json")
    if ok then json = result end
end

-- Serialize writes; changes made while a write is pending are saved together next.
local function Save()
    if not remember or not loaded or not dirty or writing
        or json == nil or G.TheSim == nil or G.TheSim.SetPersistentString == nil then
        return
    end
    local snapshot = {}
    for key, value in pairs(values) do snapshot[key] = value end
    local ok, data = pcall(json.encode, {version = 1, initial_till_radius = initial_radius, values = snapshot})
    if not ok then return end
    dirty, writing = false, true
    local sent = pcall(function()
        G.TheSim:SetPersistentString(storage_key, data, false, function(success)
            writing = false
            if success == false then
                dirty = true
            else
                Save()
            end
        end)
    end)
    if not sent then dirty, writing = true, false end
end

local function FinishLoad(success, data)
    if loaded then return end
    if success and type(data) == "string" and json ~= nil then
        local ok, saved = pcall(json.decode, data)
        if ok and type(saved) == "table" and saved.version == 1 and type(saved.values) == "table" then
            local config_changed = saved.initial_till_radius ~= initial_radius
            for key in pairs(values) do
                if not touched[key] and IsAllowed(key, saved.values[key])
                    and (key ~= "till_radius" or not config_changed) then
                    values[key] = saved.values[key]
                end
            end
            -- Store the new config baseline even when no shortcut is used this session.
            dirty = dirty or config_changed
        end
    end
    loaded = true
    Save()
end

local function Set(key, value)
    if not IsAllowed(key, value) then return false end
    touched[key] = true
    if values[key] ~= value or not loaded then
        values[key] = value
        dirty = true
        Save()
    end
    return true
end

if remember and json ~= nil and G.TheSim ~= nil and G.TheSim.GetPersistentString ~= nil then
    local ok = pcall(function()
        G.TheSim:GetPersistentString(storage_key, FinishLoad)
    end)
    if not ok then FinishLoad(false) end
else
    FinishLoad(false)
end

return
{
    Get = function(key) return values[key] end,
    Set = Set,
}
end

return MakeControllerSettings
