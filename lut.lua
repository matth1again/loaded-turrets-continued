--[[
lut generates tables with pre-calculated reverse lookups to avoid scanning while
building prototypes
]]

local Set = require("set")

---@type {[string]: {[string]:true}}
items_by_placeresult = {}
for _, i in pairs(data.raw["item"]) do
  if i.place_result then
    local set = items_by_placeresult[i.place_result]
    if not set then
      set = Set:new()
      items_by_placeresult[i.place_result] = set
    end
    set:add { i.name }
  end
end

---@type {[string]: {[string]:true}}
techs_by_recipe = {}
---@type {[string]: {[string]:true}}
techs_by_item = {}
for _, tech in pairs(data.raw["technology"]) do
  for _, e in pairs(tech.effects or {}) do
    if e.type == "unlock-recipe" then
      local set = techs_by_recipe[e.recipe]
      if not set then
        set = Set:new()
        techs_by_recipe[e.recipe] = set
      end
      set:add { tech.name }

      -- Also index by the item(s) this recipe actually produces, since a recipe's
      -- own name doesn't always match the name of the item it produces (e.g. some
      -- mods name a recipe differently than its result item).
      local recipe = data.raw["recipe"][e.recipe]
      if recipe then
        for _, result in pairs(recipe.results or {}) do
          if (result.type or "item") == "item" and result.name then
            local iset = techs_by_item[result.name]
            if not iset then
              iset = Set:new()
              techs_by_item[result.name] = iset
            end
            iset:add { tech.name }
          end
        end
      end
    end
  end
end

---@type {[string]: {[string]:true}}
recipes_by_result = {}
for _, recipe in pairs(data.raw["recipe"]) do
  for _, result in pairs(recipe.results or {}) do
    if (result.type or "item") == "item" and result.name then
      local set = recipes_by_result[result.name]
      if not set then
        set = Set:new()
        recipes_by_result[result.name] = set
      end
      set:add { recipe.name }
    end
  end
end

-- Whether an item can actually be obtained: either some recipe that produces it is
-- enabled from the start of the game, or some technology unlocks a recipe that
-- produces it. If neither is true, the item is a leftover that nothing can ever
-- craft (e.g. a mod redefines an ammo's progression and leaves the old recipe
-- permanently disabled instead of removing the item outright).
---@param item_name string
---@return boolean
function item_is_obtainable(item_name)
  for recipe_name in pairs(recipes_by_result[item_name] or {}) do
    local recipe = data.raw["recipe"][recipe_name]
    if recipe and recipe.enabled ~= false then
      return true
    end
  end
  return techs_by_item[item_name] ~= nil
end

---@type {[string]: {[string]:true}}
ammo_names_by_category = {}
for _, ammo in pairs(data.raw["ammo"]) do
  local set = ammo_names_by_category[ammo.ammo_category]
  if not set then
    set = Set:new()
    ammo_names_by_category[ammo.ammo_category] = set
  end
  set:add { ammo.name }
end

---@type {[string]: data.AmmoItemPrototype[]}
ammo_by_category = {}
do
  for name, ammos in pairs(ammo_names_by_category) do
    local cat = {}
    for ammoname in pairs(ammos) do
      if item_is_obtainable(ammoname) then
        table.insert(cat, data.raw["ammo"][ammoname])
      end
    end
    table.sort(cat, function(a1, a2) return a1.order < a2.order end)
    ammo_by_category[name] = cat
  end
end

---@type {[string]: {[string]:true}}
tech_transitive_prerequisites = {}
do
  function resolve(tech_name)
    local stack, seen = { tech_name }, {}
    while #stack > 0 do
      local name = stack[#stack]

      if tech_transitive_prerequisites[name] then
        table.remove(stack)
        goto continue
      end

      local prereqs, ok = Set:new(data.raw["technology"][name].prerequisites or {}), true
      for _, pname in pairs(data.raw["technology"][name].prerequisites or {}) do
        local pp = tech_transitive_prerequisites[pname]
        if pp then
          prereqs:union { pp }
        else
          ok = false
          table.insert(stack, pname)
        end
      end

      if ok then
        tech_transitive_prerequisites[name] = prereqs
        table.remove(stack)
      elseif seen[name] then
        log("cycle detected calculating technology prerequisites: " .. serpent.dump(stack))
        tech_transitive_prerequisites = nil
        return "error"
      end
      seen[name] = true

      ::continue::
    end
  end

  for _, tech in pairs(data.raw["technology"]) do
    if resolve(tech.name) == "error" then break end
  end
end
