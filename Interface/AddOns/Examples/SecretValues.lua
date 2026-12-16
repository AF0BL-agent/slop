local function ReadableNumber(value)
    local readable, secret = pcall(issecretvalue, value)
    if readable and secret then
        return nil
    end
    if type(value) ~= "number" then
        return nil
    end
    return value
end

local function CallSafely(func, ...)
    local ok, result = pcall(func, ...)
    return ok, result
end
