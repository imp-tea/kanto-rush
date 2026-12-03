-- Materialize the editor's expected original values from the player's import.
local M = {}
function M.expand(patch, base, context)
  for key, value in pairs(patch.expectedBaseline) do
    assert(base.baseline[key] == value, "Story map baseline changed: " .. patch.map_id .. "/" .. key)
  end
  patch.storyEdits, patch.expectedBaseline = nil, nil
  patch.baseline = base.baseline
  for _, edit in ipairs(patch.changes) do
    local geometry = base.baseline.geometry
    if edit.x < geometry.width and edit.y < geometry.height then
      edit.before = assert(base.cells[edit.y * geometry.width + edit.x + 1])
    else
      edit.before = assert(patch.geometry.fill)
    end
  end
  local positions = {}
  for _, marker in ipairs(context.markers) do positions[marker.key] = {x=marker.x, y=marker.y} end
  for _, edit in ipairs(patch.event_moves or {}) do edit.before = assert(positions[edit.key]) end
end
return M
