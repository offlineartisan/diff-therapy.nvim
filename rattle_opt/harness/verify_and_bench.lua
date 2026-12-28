local ffi = require "ffi"

ffi.cdef [[
  uint32_t diff_therapy_rattle_classify_base(const uint8_t *line_ptr, size_t line_len);
  uint32_t diff_therapy_rattle_classify_opt(const uint8_t *line_ptr, size_t line_len);
]]

local so_path = arg[1] or "rattle_opt/build/libdiff_therapy_rattle.so"
local lib = ffi.load(so_path)

local modes = { ALL = 1, OURS = 2, THEIRS = 3, BASE = 4 }
local markers = {
  ours = "^<<<<<<< ",
  theirs = "^>>>>>>> ",
  base = "^||||||| ",
  delimiter = "^=======$",
}

local Contents = {}
Contents.__index = Contents
function Contents:new(mode)
  return setmetatable({ lines = {}, hunks = {}, mode = mode }, self)
end
function Contents:insert(mode, hunk, line)
  if not self.hunks[hunk] then
    self.hunks[hunk] = { lines = {}, mode = mode }
  end
  table.insert(self.hunks[hunk].lines, line)
  table.insert(self.lines, line)
end

-- Exact upstream get_contents (commit 65f324e)
local function upstream_get_contents(lines)
  local hunk = 1
  local mode = modes.ALL
  local contents = {
    ours = Contents:new(modes.OURS),
    theirs = Contents:new(modes.THEIRS),
    base = Contents:new(modes.BASE),
  }
  for _, line in ipairs(lines) do
    if string.find(line, markers.ours) then
      hunk = hunk + 1
      mode = modes.OURS
    elseif string.find(line, markers.base) then
      mode = modes.BASE
    elseif string.find(line, markers.delimiter) then
      mode = modes.THEIRS
    elseif string.find(line, markers.theirs) then
      hunk = hunk + 1
      mode = modes.ALL
    else
      if mode == modes.ALL then
        contents.ours:insert(mode, hunk, line)
        contents.theirs:insert(mode, hunk, line)
        contents.base:insert(mode, hunk, line)
      elseif mode == modes.OURS then
        contents.ours:insert(mode, hunk, line)
      elseif mode == modes.THEIRS then
        contents.theirs:insert(mode, hunk, line)
      elseif mode == modes.BASE then
        contents.base:insert(mode, hunk, line)
      else
        error "Unknown mode?"
      end
    end
  end
  return contents
end

-- Native backport candidate
local function native_get_contents(lines)
  local hunk = 1
  local mode = modes.ALL
  local contents = {
    ours = Contents:new(modes.OURS),
    theirs = Contents:new(modes.THEIRS),
    base = Contents:new(modes.BASE),
  }

  local ours_lines = contents.ours.lines
  local theirs_lines = contents.theirs.lines
  local base_lines = contents.base.lines
  local ours_hunks = contents.ours.hunks
  local theirs_hunks = contents.theirs.hunks
  local base_hunks = contents.base.hunks

  local ours_n, theirs_n, base_n = 0, 0, 0
  local ours_hl, theirs_hl, base_hl
  local ours_hn, theirs_hn, base_hn = 0, 0, 0

  local byte = string.byte
  local sub = string.sub
  local ALL, OURS, THEIRS, BASE = modes.ALL, modes.OURS, modes.THEIRS, modes.BASE

  for _, line in ipairs(lines) do
    local b0 = byte(line, 1)
    if b0 == 60 and sub(line, 1, 8) == "<<<<<<< " then
      hunk = hunk + 1
      mode = OURS
      ours_hl, theirs_hl, base_hl = nil, nil, nil
    elseif b0 == 124 and sub(line, 1, 8) == "||||||| " then
      mode = BASE
    elseif b0 == 61 and line == "=======" then
      mode = THEIRS
    elseif b0 == 62 and sub(line, 1, 8) == ">>>>>>> " then
      hunk = hunk + 1
      mode = ALL
      ours_hl, theirs_hl, base_hl = nil, nil, nil
    else
      if mode == ALL then
        if not ours_hl then
          ours_hl = {}
          ours_hunks[hunk] = { lines = ours_hl, mode = mode }
          ours_hn = 0
        end
        ours_hn = ours_hn + 1
        ours_hl[ours_hn] = line
        ours_n = ours_n + 1
        ours_lines[ours_n] = line

        if not theirs_hl then
          theirs_hl = {}
          theirs_hunks[hunk] = { lines = theirs_hl, mode = mode }
          theirs_hn = 0
        end
        theirs_hn = theirs_hn + 1
        theirs_hl[theirs_hn] = line
        theirs_n = theirs_n + 1
        theirs_lines[theirs_n] = line

        if not base_hl then
          base_hl = {}
          base_hunks[hunk] = { lines = base_hl, mode = mode }
          base_hn = 0
        end
        base_hn = base_hn + 1
        base_hl[base_hn] = line
        base_n = base_n + 1
        base_lines[base_n] = line
      elseif mode == OURS then
        if not ours_hl then
          ours_hl = {}
          ours_hunks[hunk] = { lines = ours_hl, mode = mode }
          ours_hn = 0
        end
        ours_hn = ours_hn + 1
        ours_hl[ours_hn] = line
        ours_n = ours_n + 1
        ours_lines[ours_n] = line
      elseif mode == THEIRS then
        if not theirs_hl then
          theirs_hl = {}
          theirs_hunks[hunk] = { lines = theirs_hl, mode = mode }
          theirs_hn = 0
        end
        theirs_hn = theirs_hn + 1
        theirs_hl[theirs_hn] = line
        theirs_n = theirs_n + 1
        theirs_lines[theirs_n] = line
      elseif mode == BASE then
        if not base_hl then
          base_hl = {}
          base_hunks[hunk] = { lines = base_hl, mode = mode }
          base_hn = 0
        end
        base_hn = base_hn + 1
        base_hl[base_hn] = line
        base_n = base_n + 1
        base_lines[base_n] = line
      else
        error "Unknown mode?"
      end
    end
  end
  return contents
end

local function ffi_get_contents(lines, classify_fn)
  local hunk = 1
  local mode = modes.ALL
  local contents = {
    ours = Contents:new(modes.OURS),
    theirs = Contents:new(modes.THEIRS),
    base = Contents:new(modes.BASE),
  }
  for _, line in ipairs(lines) do
    local cls = classify_fn(ffi.cast("const uint8_t*", line), #line)
    if cls == 1 then
      hunk = hunk + 1
      mode = modes.OURS
    elseif cls == 2 then
      mode = modes.BASE
    elseif cls == 3 then
      mode = modes.THEIRS
    elseif cls == 4 then
      hunk = hunk + 1
      mode = modes.ALL
    else
      if mode == modes.ALL then
        contents.ours:insert(mode, hunk, line)
        contents.theirs:insert(mode, hunk, line)
        contents.base:insert(mode, hunk, line)
      elseif mode == modes.OURS then
        contents.ours:insert(mode, hunk, line)
      elseif mode == modes.THEIRS then
        contents.theirs:insert(mode, hunk, line)
      elseif mode == modes.BASE then
        contents.base:insert(mode, hunk, line)
      end
    end
  end
  return contents
end

local function deep_eq(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, v in pairs(a) do
    if not deep_eq(v, b[k]) then return false end
  end
  for k in pairs(b) do
    if a[k] == nil then return false end
  end
  return true
end

-- Edge-case parity corpus
local edge_cases = {
  {},
  { "fn main() {}", "    println!(\"hi\");", "}" },
  {
    "<<<<<<< HEAD",
    "ours1",
    "||||||| base",
    "base1",
    "=======",
    "theirs1",
    ">>>>>>> main",
  },
  {
    "pre",
    "<<<<<<<",
    "<<<<<<<HEAD",
    "|||||||",
    "|||||||base",
    "======",
    "========",
    "======= ",
    " =======",
    ">>>>>>>",
    ">>>>>>>main",
    " <<<<<<< HEAD",
    "<<<<<<< HEAD",
    "a",
    "||||||| abc",
    "b",
    "=======",
    "c",
    ">>>>>>> dev",
    "post",
  },
  {
    "header",
    "||||||| stray_before_ours",
    "base_stray",
    "<<<<<<< HEAD",
    "=======",
    ">>>>>>> dev",
    "<<<<<<< HEAD2",
    "only_ours",
    ">>>>>>> dev2",
    "tail",
  },
}

for idx, lines in ipairs(edge_cases) do
  local ref = upstream_get_contents(lines)
  local nat = native_get_contents(lines)
  local rb = ffi_get_contents(lines, lib.diff_therapy_rattle_classify_base)
  local ro = ffi_get_contents(lines, lib.diff_therapy_rattle_classify_opt)
  assert(deep_eq(ref, nat), "native mismatch on edge case " .. idx)
  assert(deep_eq(ref, rb), "rattle-base mismatch on edge case " .. idx)
  assert(deep_eq(ref, ro), "rattle-opt mismatch on edge case " .. idx)
end

-- Build realistic deterministic corpora
local function build_corpus(n_blocks, context_lines)
  local lines = {}
  local k = 0
  for b = 1, n_blocks do
    for c = 1, context_lines do
      k = k + 1
      lines[k] = string.format("    local value_%d = compute_item(%d, %d)", b, c, b + c)
    end
    k = k + 1; lines[k] = "<<<<<<< HEAD"
    k = k + 1; lines[k] = string.format("    return handle_ours(%d)", b)
    k = k + 1; lines[k] = string.format("    -- ours comment %d", b)
    k = k + 1; lines[k] = "||||||| 9f3c2a1"
    k = k + 1; lines[k] = string.format("    return handle_base(%d)", b)
    k = k + 1; lines[k] = "======="
    k = k + 1; lines[k] = string.format("    return handle_theirs(%d)", b)
    k = k + 1; lines[k] = ">>>>>>> origin/main"
  end
  return lines
end

local corpus_small = build_corpus(20, 42)   -- 1,000 lines, 20 conflicts
local corpus_large = build_corpus(500, 92)  -- 50,000 lines, 500 conflicts
local corpus_clean = {}
for i = 1, 50000 do
  corpus_clean[i] = string.format("local line_%d = 'some typical lua source line %d'", i, i)
end

-- Verify full parity on large corpus
do
  local ref = upstream_get_contents(corpus_small)
  local nat = native_get_contents(corpus_small)
  local rb = ffi_get_contents(corpus_small, lib.diff_therapy_rattle_classify_base)
  local ro = ffi_get_contents(corpus_small, lib.diff_therapy_rattle_classify_opt)
  assert(deep_eq(ref, nat), "native mismatch on corpus_small")
  assert(deep_eq(ref, rb), "rattle-base mismatch on corpus_small")
  assert(deep_eq(ref, ro), "rattle-opt mismatch on corpus_small")
  assert(deep_eq(upstream_get_contents(corpus_large), native_get_contents(corpus_large)), "native mismatch on corpus_large")
end
print("PARITY PASS: all edge cases + 1k/50k corpora match 100% across upstream, native, rattle-base, rattle-opt")

if arg[2] == "--bench" then
  local function median(t)
    table.sort(t)
    local m = math.floor(#t / 2)
    if #t % 2 == 1 then return t[m + 1] else return (t[m] + t[m + 1]) / 2 end
  end

  local function bench(name, lines, rounds)
    local t_up, t_nat, t_rb, t_ro = {}, {}, {}, {}
    -- Warm-up
    for _ = 1, 5 do
      upstream_get_contents(lines)
      native_get_contents(lines)
      ffi_get_contents(lines, lib.diff_therapy_rattle_classify_base)
      ffi_get_contents(lines, lib.diff_therapy_rattle_classify_opt)
    end
    for r = 1, rounds do
      local t0 = os.clock()
      local c1 = upstream_get_contents(lines)
      local t1 = os.clock()
      local c2 = native_get_contents(lines)
      local t2 = os.clock()
      local c3 = ffi_get_contents(lines, lib.diff_therapy_rattle_classify_base)
      local t3 = os.clock()
      local c4 = ffi_get_contents(lines, lib.diff_therapy_rattle_classify_opt)
      local t4 = os.clock()
      assert(#c1.ours.lines == #c2.ours.lines and #c1.ours.lines == #c3.ours.lines and #c1.ours.lines == #c4.ours.lines)
      t_up[r] = (t1 - t0) * 1000
      t_nat[r] = (t2 - t1) * 1000
      t_rb[r] = (t3 - t2) * 1000
      t_ro[r] = (t4 - t3) * 1000
    end
    local m_up, m_nat, m_rb, m_ro = median(t_up), median(t_nat), median(t_rb), median(t_ro)
    print(string.format(
      "BENCH %-18s | upstream=%.3f ms | native=%.3f ms (%.2fx) | rattle-base=%.3f ms | rattle-opt=%.3f ms",
      name, m_up, m_nat, m_up / m_nat, m_rb, m_ro
    ))
  end

  bench("1k_20conflicts", corpus_small, 30)
  bench("50k_500conflicts", corpus_large, 25)
  bench("50k_no_conflicts", corpus_clean, 25)
end
