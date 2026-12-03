--!strict
-- Payload validation for remote arguments. Never trust client types or values.

local Validate = {}

function Validate.finiteNumber(v: any): boolean
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

function Validate.integerInRange(v: any, min: number, max: number): boolean
	return Validate.finiteNumber(v) and v == math.floor(v) and v >= min and v <= max
end

function Validate.shortString(v: any, maxLen: number): boolean
	return type(v) == "string" and #v > 0 and #v <= maxLen and string.find(v, "^[%w_%-]+$") ~= nil
end

function Validate.knownId(v: any, registry: { [string]: any }): boolean
	return Validate.shortString(v, 64) and registry[v] ~= nil
end

return Validate
