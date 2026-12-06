---@meta
-- busted test framework stubs.

---@param desc string
---@param fn fun()
function describe(desc, fn) end

---@param desc string
---@param fn fun()
function it(desc, fn) end

---@param fn fun()
function before_each(fn) end

---@param fn fun()
function after_each(fn) end

---@param fn fun()
function setup(fn) end

---@param fn fun()
function teardown(fn) end

---@class BustedAssert
---@field equals fun(expected:any, actual:any, msg:string?)
---@field same fun(expected:any, actual:any, msg:string?)
---@field is_true fun(actual:any, msg:string?)
---@field is_false fun(actual:any, msg:string?)
---@field is_nil fun(actual:any, msg:string?)
---@field is_not_nil fun(actual:any, msg:string?)
---@field matches fun(pattern:string, actual:string, msg:string?)
---@field has_error fun(fn:fun(), err:any?)
---@field has_no_error fun(fn:fun())

---@type BustedAssert
assert = nil
