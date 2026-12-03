-- Test entry point:  lune run tests/run.luau   (from repo root)
local process = require("@lune/process")
local T = require("./TestKit")

local root = process.cwd
if string.sub(root, -1) == "/" then
	root = string.sub(root, 1, -2)
end

print("THE SALVAGE M1 test run")
local started = os.clock()
require("./unit/core_basics.spec")()
require("./unit/digging.spec")()
require("./unit/economy_combat_vitals.spec")()
require("./integration/loop.spec")()
require("./integration/realtime.spec")()
require("./integration/syntax.spec")(root)

local r = T.results()
print(string.format("\n%d passed, %d failed (%.2f s)", r.passed, r.failed, os.clock() - started))
for _, f in r.failures do
	print("\n--- FAILURE ---\n" .. f)
end
process.exit(if r.failed == 0 then 0 else 1)
