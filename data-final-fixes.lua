require("icons")
require("lut")

local base_icon = { icon = "__loaded-turrets-continued__/graphics/icon-circular-transparent.png", icon_size = 64, icon_mipmaps = 3, base_icon = true }

function first(tbl)
  return pairs(tbl)(tbl)
end

-- Add tech_name to the prerequisites list `pre`, unless it's already present or
-- already transitively implied by another prerequisite already in the list.
local function add_prereq(pre, tech_name)
  for _, p in pairs(pre) do
    if p == tech_name then return end
    if tech_transitive_prerequisites and tech_transitive_prerequisites[p] and tech_transitive_prerequisites[p][tech_name] then
      return
    end
  end
  table.insert(pre, tech_name)
end

---@param a data.TechnologyUnit
---@param b data.TechnologyUnit
---@return data.TechnologyUnit
function technologyunit_max(a, b)
  local ingredients = table.deepcopy(a.ingredients)
  for _, i2 in pairs(b.ingredients) do
    local i2name = i2[1] or i2.name
    for _, i1 in pairs(a.ingredients) do
      local i1name = i1[1] or i1.name
      if i1name == i2name then
        if i1[1] then
          i1[2] = math.max(i1[2], i2[2] or i2.amount)
        else
          i1.amount = math.max(i1.amount, i2[2] or i2.amount)
        end
        goto continue
      end
    end
    table.insert(ingredients, i2)
    ::continue::
  end
  return {
    time = math.max(a.time, b.time),
    count = math.max(a.count, b.count),
    ingredients = ingredients
  }
end

---@type data.ItemSubGroup[], data.ItemPrototype[], data.RecipePrototype[], data.EntityPrototype[], data.TechnologyPrototype[]
local subgroups, items, recipes, entities, technologies = {}, {}, {}, {}, {}

for _, turret in pairs(data.raw["ammo-turret"]) do
  local turretitems = items_by_placeresult[turret.name]
  if not turretitems then
    log("turret does not have an item that places it, skipping: " .. serpent.dump(turret))
    goto continue
  end
  local turretitem = data.raw["item"][first(turretitems)]
  local _, ammocategory = first(turret.attack_parameters.ammo_categories or
    { turret.attack_parameters.ammo_category or turret.attack_parameters.ammo_type.category })
  local ammos = ammo_by_category[ammocategory]
  if not ammos then
    log("no valid ammo for turret, skipping: " .. serpent.dump { turret = turret, ammo_categories = ammo_by_category })
    goto continue
  end
  ---@type {[integer]: {[integer]: data.TechnologyModifier}}
  local techeffects_by_count = {}

  for countidx, count in pairs({ turret.automated_ammo_count }) do
    local countorder = ("ab"):sub(countidx, countidx) .. "[" .. count .. "]"
    local subgroup = "loaded-turrets-continued_" .. turret.name .. "_" .. count
    techeffects_by_count[countidx] = {}

    for ammoidx, ammo in ipairs(ammos) do
      local name = "loaded-turrets-continued_" .. turret.name .. "_" .. ammo.name .. "_" .. count
      local localised_name = { "loaded-turrets-continued.name", { "entity-name." .. turret.name }, tostring(count), { "item-name." .. ammo.name } }
      local order = turretitem.order .. "-" .. ammo.order .. "-" .. countorder

      local icons = icon_combinator {
        { base_icon,  {} },
        { turretitem, { scale = .9, shift = { -0.1, -0.1 } } },
        { ammo,       { scale = .75, shift = { 0.2, 0.2 } } },
        { ammo,       { scale = .75, shift = { 0, 0.2 } } },
      }
      if countidx == 1 then
        table.remove(icons)
      end

      table.insert(items, {
        type = "item",
        name = name,
        localised_name = localised_name,
        localised_description = { "loaded-turrets-continued.description", { "entity-name." .. turret.name } },
        icons = icons,
        subgroup = subgroup,
        order = order,
        place_result = name,
        stack_size = math.max(turretitem.stack_size / 2, 1),
      } --[[ @as data.ItemPrototype ]])

      table.insert(recipes, {
        type = "recipe",
        name = name,
        localised_name = localised_name,
        order = order,
        enabled = false,
        energy_required = 0.5,
        ingredients = {
          { type = "item", name = turretitem.name, amount = 1 },
          { type = "item", name = "electronic-circuit", amount = 1 },
          { type = "item", name = ammo.name, amount = count },
        },
        results = { { type = "item", name = name, amount = 1 } },
      } --[[ @as data.RecipePrototype ]])

      table.insert(entities, util.merge { turret, {
        name = name,
        localised_name = localised_name,
        order = order,
      } })

      techeffects_by_count[countidx][ammoidx] = { type = "unlock-recipe", recipe = name }
    end

    if #ammos == 0 then goto continue end

    table.insert(subgroups, {
      type = "item-subgroup",
      group = "combat",
      name = subgroup,
      order = "gg-" .. turretitem.order .. "-" .. countorder,
    } --[[ @as data.ItemSubGroup ]])
  end

  local mil1 = data.raw["technology"]["military"]
  local turrettech = data.raw["technology"][first(techs_by_item[turretitem.name] or {})]
  local turrettechicons = get_icons(turrettech) or get_icons(turretitem)
  local techorder = (turrettech and turrettech.order) or "a-j-a"

  -- Split the remaining ammo types (index 2 onward) into ones with a real unlock tech
  -- and ones with none at all. An ammo with no discoverable unlock tech (e.g. it's
  -- enabled from the start, or a mod restructured its tech tree so it's not gated by
  -- a normal unlock-recipe effect) is folded into tier 1 alongside the base ammo.
  local notech_indices = {}
  local extra_tiers = {}
  for ammoidx = 2, #ammos do
    local unlocktech = first(techs_by_item[ammos[ammoidx].name] or {})
    if not unlocktech then
      table.insert(notech_indices, ammoidx)
    else
      local last = extra_tiers[#extra_tiers]
      if last and last.tech_name == unlocktech then
        table.insert(last.ammo_indices, ammoidx)
      else
        table.insert(extra_tiers, { tech_name = unlocktech, ammo_indices = { ammoidx } })
      end
    end
  end

  -- Tier 1: the turret's default/base ammo type, plus any ammo type with no unlock
  -- tech of its own. Gated on military-1.
  local pre1, unit1
  if turrettech then
    pre1 = { turrettech.name }
    unit1 = technologyunit_max(turrettech.unit, mil1.unit)
    add_prereq(pre1, mil1.name)
  else
    pre1 = { mil1.name }
    unit1 = mil1.unit
  end
  local tier1effects = { techeffects_by_count[1][1] }
  for _, ammoidx in ipairs(notech_indices) do
    table.insert(tier1effects, techeffects_by_count[1][ammoidx])
  end
  local tier1name = "loaded-turrets-continued_" .. turret.name
  table.insert(technologies, {
    type = "technology",
    name = tier1name,
    localised_name = { "loaded-turrets-continued.tech-name", { "entity-name." .. turret.name } },
    localised_description = { "loaded-turrets-continued.tech-description", { "entity-name." .. turret.name }, { "ammo-category-name." .. ammocategory } },
    unit = unit1,
    prerequisites = pre1,
    effects = tier1effects,
    icons = icon_combinator {
      { base_icon,       {} },
      { turrettechicons, { scale = 0.9, shift = { -0.1, -0.1 } } },
      { get_icons(ammos[1]), { scale = .6, shift = { .2, .2 } } },
    },
    order = techorder .. "-" .. turretitem.order .. "-lt1",
  })

  -- Tiers 2+: one tier per distinct unlock tech found above. For vanilla bullet
  -- turrets this naturally produces an "armor piercing" tier gated on military-2
  -- and a further tier gated on the uranium ammo technology. It also works for
  -- modded ammo categories. Turrets whose ammo category only has one ammo type,
  -- or whose remaining ammo types all lack an unlock tech, just stop at tier 1.
  local prevname, prevunit = tier1name, unit1
  for tieridx, bucket in ipairs(extra_tiers) do
    local gatingtech = bucket.tech_name and data.raw["technology"][bucket.tech_name] or nil
    local pre = { prevname }
    if gatingtech then
      add_prereq(pre, gatingtech.name)
    end
    local unit = (gatingtech and gatingtech.unit) and technologyunit_max(prevunit, gatingtech.unit) or prevunit

    local effects = {}
    for _, ammoidx in ipairs(bucket.ammo_indices) do
      table.insert(effects, techeffects_by_count[1][ammoidx])
    end

    local repammoicons = get_icons(ammos[bucket.ammo_indices[1] or 1])
    local thisname = "loaded-turrets-continued_" .. turret.name .. "-" .. (tieridx + 1)
    table.insert(technologies, {
      type = "technology",
      name = thisname,
      localised_name = { "loaded-turrets-continued.tech-name-n", { "entity-name." .. turret.name }, tostring(tieridx + 1) },
      localised_description = { "loaded-turrets-continued.tech-description", { "entity-name." .. turret.name }, { "ammo-category-name." .. ammocategory } },
      unit = unit,
      prerequisites = pre,
      effects = effects,
      icons = icon_combinator {
        { base_icon,       {} },
        { turrettechicons, { scale = 0.9, shift = { -0.1, -0.1 } } },
        { repammoicons,    { scale = .6, shift = { 0.2, 0.2 } } },
        { repammoicons,    { scale = .6, shift = { 0, 0.2 } } },
      },
      order = techorder .. "-" .. turretitem.order .. "-lt" .. (tieridx + 1),
    })

    prevname, prevunit = thisname, unit
  end

  ::continue::
end

data:extend(subgroups)
data:extend(items)
data:extend(recipes)
data:extend(entities)
data:extend(technologies)

log("loaded turrets: added "
  .. #items .. " items, "
  .. #subgroups .. " item subgroups, and "
  .. #technologies .. " technologies")
