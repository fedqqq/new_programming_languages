local function fail(message) error(message, 0) end
local function path()
    return io.read("*l") or fail("Expected a path")
end
local function number(text, low, high)
    -- Decimal notation with an optional exponent; reject Lua hexadecimal literals.
    local mantissa, exponent = text:match("^([+-]?[%d%.]+)([eE][+-]?%d+)$")
    mantissa = mantissa or text
    if not (mantissa:match("^[+-]?%d+%.?%d*$") or mantissa:match("^[+-]?%.%d+$")) then return nil end
    if text ~= mantissa and not exponent then return nil end
    local x = tonumber(text)
    if x and x == x and x >= low and x <= high then return x end
end
local function main()
    if #arg ~= 0 and #arg ~= 2 then fail("Usage: lua main.lua standards report") end
    local input, output = arg[1] or path(), arg[2] or path()
    if input == output then fail("Input and output must differ") end
    local file, err = io.open(input, "r")
    if not file then fail(err) end
    local entries, seen = {}, {}
    for line in file:lines() do
        local row = #entries + 1
        line = line:gsub("\r$", "")
        local id, mass = line:match("^([A-Za-z0-9]+)\t([^\t]+)$")
        local value = mass and number(mass, 0, 1000000)
        if not value or seen[id] or row > 100 then file:close(); fail("Invalid standards, line " .. row) end
        seen[id] = true
        entries[row] = {id = id, mass = value}
    end
    file:close()
    if #entries < 2 then fail("Invalid standards, line " .. (#entries + 1) .. ": at least 2 required") end
    local count, sum_r, sum_m = 0, 0, 0
    for _, entry in ipairs(entries) do
        while true do
            io.write(string.format("%s\t%.6f: ", entry.id, entry.mass)); io.flush()
            local text = io.read("*l")
            if not text then fail("Unexpected end of input") end
            text = text:match("^%s*(.-)%s*$")
            if text == "SKIP" then break end
            local reading = number(text, -1000000, 1000000)
            if reading then
                entry.reading = reading
                count, sum_r, sum_m = count + 1, sum_r + reading, sum_m + entry.mass
                break
            end
            io.write("INVALID\n")
        end
    end
    local numerator, denominator, a, b = 0, 0
    if count >= 2 then
        local mean_r, mean_m = sum_r / count, sum_m / count
        for _, entry in ipairs(entries) do
            if entry.reading then
                numerator = numerator + (entry.reading - mean_r) * (entry.mass - mean_m)
                denominator = denominator + (entry.reading - mean_r)^2
            end
        end
        if denominator > 0 then a = numerator / denominator; b = mean_m - a * mean_r end
    end
    local report = {}
    for _, entry in ipairs(entries) do
        report[#report+1] = string.format("%s\t%.6f\t%s\n", entry.id, entry.mass,
            entry.reading and string.format("%.17g", entry.reading) or "SKIP")
    end
    if a then
        local coefficients = string.format("a %.6f\nb %.6f\n", a, b)
        report[#report+1] = coefficients
        io.write(coefficients)
        for _, entry in ipairs(entries) do
            if entry.reading then
                report[#report+1] = string.format("ERROR\t%s\t%.6f\n", entry.id, a * entry.reading + b - entry.mass)
            end
        end
    else report[#report+1] = "NO_CALIBRATION\n"; print("NO_CALIBRATION") end
    local out, open_error = io.open(output, "wb")
    if not out then fail(open_error) end
    local ok, write_error = out:write(table.concat(report))
    local closed, close_error = out:close()
    if not ok or not closed then fail(write_error or close_error) end
end
local ok, err = pcall(main)
if not ok then io.stderr:write(tostring(err), "\n"); os.exit(1) end
