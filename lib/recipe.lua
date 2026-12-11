local fds_assert = require("__fdsl__.lib.assert")
local fds_shared = require("__fdsl__.lib.shared")

---@class fds_recipe
local fds_recipe = {}

------------------------------------------------------------------------------- Find
---@section find

local find_recipe = fds_shared.find_recipe
fds_recipe.find = fds_shared.find_recipe

---Gets all recipes that have the given ingredient.
---@param ingredient_name string Name of the ingredient to search for.
---@return table recipes All matching recipes.
function fds_recipe.find_by_ingredient(ingredient_name)
	local matches = {}
	for _,recipe in pairs(data.raw.recipe) do
		for _,ingredient in pairs(recipe.ingredients or {}) do
			if ingredient.name == ingredient_name then
				table.insert(matches, recipe.name)
				goto continue
			end
		end
		::continue::
	end
	return matches
end

---Returns all recipes that have the given crafting category.
---@param category_name string Name of the category to search for.
---@return data.RecipePrototype[] recipes All recipes with the given category.
function fds_recipe.find_by_category(category_name)
	local matches = {}
	for _,recipe in pairs(data.raw.recipe) do
		if recipe.categories then
			for _,category in pairs(recipe.categories) do
				if category == category_name then
					table.insert(matches, recipe.name)
					goto continue
				end
			end
		elseif category_name == "crafting" then
			table.insert(matches, recipe.name)
		end
		::continue::
	end
	return matches
end

---Returns all recipes that have the given result.
---@param result_name string Name of the result to search for.
---@return data.RecipePrototype[] recipes All recipes with the given result.
function fds_recipe.find_by_result(result_name)
	local matches = {}
	for _,recipe in pairs(data.raw.recipe) do
		for _,result in pairs(recipe.results or {}) do
			if result.name == result_name then
				table.insert(matches, recipe.name)
				goto continue
			end
		end
		::continue::
	end
	return matches
end

------------------------------------------------------------------------------- Categories
---@section categories

---Checks whether the recipe has the given crafting category.
---@param recipe_in string|data.RecipePrototype The recipe to check.
---@param category_name string Name of the category to search for.
---@return boolean has_category Returns true if the recipe has the given crafting category.
function fds_recipe.has_category(recipe_in, category_name)
	local recipe = find_recipe(recipe_in)
	if recipe then
		if recipe.categories == nil then
			return category_name == "crafting"
		end
		for _,category in pairs(recipe.categories) do
			if category == category_name then
				return true
			end
		end
	end
	return false
end

---Checks whether the recipe has any of the given crafting categories.
---@param recipe_in string|data.RecipePrototype The recipe to check.
---@param category_map table A table with ["category-name"] = true. A list can be converted to a map with util.list_to_map from __core__.lualib.util
---@return boolean any_contained Returns true if the recipe has any of the given crafting categories.
function fds_recipe.has_any_category(recipe_in, category_map)
	local recipe = find_recipe(recipe_in)
	fds_assert.ensure(type(category_map) == "table")
	if recipe then
		if recipe.categories == nil then
			return category_map["crafting"] == true
		end
		for _,category in pairs(recipe.categories) do
			if category_map[category] == true then
				return true
			end
		end
	end
	return false
end

---Adds the given crafting category to the recipe, if it doesn't already have it.
---@param recipe_in string|data.RecipePrototype The recpie to modify.
---@param category_name string Name of the category to add.
---@return string[]? categories New list of categories for the recipe.
function fds_recipe.add_category(recipe_in, category_name)
	local recipe = find_recipe(recipe_in)
	fds_assert.ensure(data.raw["recipe-category"][category_name], "fds_recipe.add_category: Recipe category `%s` does not exist.", category_name)
	if recipe then
		if not recipe.categories then
			recipe.categories = {category_name}
			return recipe.categories
		end

		if not fds_recipe.has_category(recipe, category_name) then
			table.insert(recipe.categories, category_name)
		end

		return recipe.categories
	end
end

---Removes the given crafting category from the recipe.
---Since {} is an invalid entry for data.RecipePrototype.categories, the default behavior is setting the categories to nil.
---This implicitly means that the recipe is added to the default "crafting" crafting category.
---Either use allow_empty to let it become {}, or add categories first before removing to avoid this scenario.
---@param recipe_in string|data.RecipePrototype The recipe to modify.
---@param category_name string Name of the category to remove.
---@param allow_empty boolean? If true, will allow the categories table to be {}, which is normally invalid.
---@return boolean was_removed Returns true if the recipe 
function fds_recipe.remove_category(recipe_in, category_name, allow_empty)
	local recipe = find_recipe(recipe_in)
	if recipe then
		if recipe.categories then
			for i,recipe_category in pairs(recipe.categories) do
				if category_name == recipe_category then
					table.remove(recipe.categories, i)
					if #recipe.categories == 0 and allow_empty ~= true then
						recipe.categories = nil
					end
					return true
				end
			end
		elseif category_name == "crafting" and allow_empty then
			recipe.categories = {}
		end
	end
	return false
end

---Replaces the given crafting category for the recipe with another category.
---Will NOT add new_category if old_category was not present.
---If new_category already exists, old_category will be removed
---@param recipe_in string|data.RecipePrototype The recipe to modify.
---@param old_category string The category to replace.
---@param new_category string The new category to give the recipe.
---@return boolean was_replaced Returns true if the replace was new category was successfully applied.
function fds_recipe.replace_category(recipe_in, old_category, new_category)
	local recipe = find_recipe(recipe_in)
	fds_assert.ensure(data.raw["recipe-category"][new_category], "fds_recipe.replace_category: Recipe category `%s` does not exist.", new_category)
	if recipe then
		if recipe.categories then
			for i,category in pairs(recipe.categories) do
				if category == old_category then
					if fds_recipe.has_category(recipe, new_category) then
						table.remove(recipe.categories, i)
					else
						recipe.categories[i] = new_category
					end
					return true
				end
			end
			if fds_recipe.has_category(recipe, new_category) then
				return true
			end
		elseif old_category == "crafting" then
			recipe.categories = {new_category}
			return true
		end
	end
	return false
end

---Prefer to use the above, such as replace_category("recipe", "crafting", "hand-crafting"). This is very prone to causing compatibility issues.
---@param recipe_in string|data.RecipePrototype The recipe to modify.
---@param categories string[]
function fds_recipe.set_categories(recipe_in, categories)
	local recipe = find_recipe(recipe_in)
	if recipe then
		recipe.categories = categories
	end
end

------------------------------------------------------------------------------- Crafting time
---@section time

---Gets how long it takes to craft a recipe by default.
---@param recipe_in string|data.RecipePrototype The recipe to check.
---@return number? energy_required The crafting time, if the recipe exists.
function fds_recipe.get_time(recipe_in)
	local recipe = find_recipe(recipe_in)
	if recipe then
		return recipe.energy_required or 0.5
	end
end

---Multiplies the crafting time of the given recipe.
---@param recipe_in string|data.RecipePrototype The recipe to modify.
---@param time_scalar number How much to multiply the energy_required by. Must be positive
---@return number? energy_required The new crafting time.
function fds_recipe.scale_time(recipe_in, time_scalar)
	local recipe = find_recipe(recipe_in)
	fds_assert.ensure(time_scalar > 0, "Number for scale_time must be positive.")
	if recipe then
		recipe.energy_required = (recipe.energy_required or 0.5) * time_scalar
		return recipe.energy_required
	end
end

---Increases the crafting time of the given recipe.
---@param recipe_in string|data.RecipePrototype The recipe to modify.
---@param time_to_add number Amount to increase the crafting time.
---@return number? energy_required The new crafting time.
function fds_recipe.add_time(recipe_in, time_to_add)
	local recipe = find_recipe(recipe_in)
	if recipe then
		recipe.energy_required = (recipe.energy_required or 0.5) + time_to_add
		return recipe.energy_required
	end
end

---Override the crafting time of the given recipe.
---@param recipe_in string|data.RecipePrototype The recipe to modify.
---@param new_time number Amount to set the crafting time to.
function fds_recipe.set_time(recipe_in, new_time)
	local recipe = find_recipe(recipe_in)
	if recipe then
		recipe.energy_required = new_time
	end
end

------------------------------------------------------------------------------- Ingredients
---@section ingredients

---Gets the ingredient from the recipe, if it exists.
---@param recipe_in string|data.RecipePrototype Name of the recipe (eg "iron-gear-wheel") or the recipe itself.
---@param ingredient_name data.ItemName|data.FluidName Name of ingredient to find.
---@return integer? index Index in the ingredient list, if it exists.
---@return data.IngredientPrototype? ingredient The ingredient prototype, if it exists.
function fds_recipe.get_ingredient(recipe_in, ingredient_name)
	assert(type(ingredient_name) == "string")
	local recipe, recipe_name = find_recipe(recipe_in)
	assert(recipe or not FDS_ASSERT, string.format("fds_recipe.get_ingredient: recipe `%s` does not exist.", recipe_name))
	if recipe and recipe.ingredients then
		for index,ingredient in pairs(recipe.ingredients) do
			if ingredient.name == ingredient_name then
				return index,ingredient
			end
		end
	end
	return nil,nil
end

---Adds an ingredient to a recipe. Specify the ingredient in its standard format.
---If the ingredient already exists, 
---
---**Example:**
---```lua
---local frep = require("__fdsl__.lib.recipe")
---frep.add_ingredient("assembling-machine-3", {type="fluid", name="lubricant", amount=10}) -- Adds 10 lubricant
---frep.add_ingredient("assembling-machine-3", {type="item", name="speed-module", amount=1}) -- Increases speed module cost from 4 to 5
---```
---@param recipe_in string|data.RecipePrototype The recipe to modify.
---@param new_ingredient data.ItemIngredientPrototype|data.FluidIngredientPrototype The ingredient to add, as a prototype.
---@param allow_combine boolean? Unless explicitly set to false, the new ingredient will be combined with existing ingredients.
---@param index integer? Index to insert the ingredient. Adds to the end if not specified.
---@return boolean success
function fds_recipe.add_ingredient(recipe_in, new_ingredient, allow_combine, index)
	assert(type(new_ingredient) == "table", string.format("fds_recipe.add_ingredient: new_ingredient for `%s` must be an IngredientPrototype.", recipe_name))
	local recipe, recipe_name = find_recipe(recipe_in)
	assert(recipe or not FDS_ASSERT, string.format("fds_recipe.add_ingredient: recipe `%s` does not exist.", recipe_name))
	if recipe then
		local _,conflict = fds_recipe.get_ingredient(recipe_in, new_ingredient.name)
		if conflict then
			if allow_combine ~= false then
				conflict.amount = conflict.amount + new_ingredient.amount
				return true
			end
		else
			if type(index) == "number" then
				table.insert(recipe.ingredients, index, new_ingredient)
			else
				table.insert(recipe.ingredients, new_ingredient)
			end
			return true
		end
	end
	return true
end

---Change the properties of a recipe's ingredient.
---Will work on properties that were previously missing.
---
---**Example:**
---```lua
---local frep = require("__fdsl__.lib.recipe")
---frep.modify_ingredient("steel-plate", "iron-plate", {amount=20}) -- Changes iron plate cost to 20
---frep.modify_ingredient("heavy-oil-cracking", "heavy-oil", {minimum_temperature = 100}) -- Sets minimum temperature to 100
---```
---@param recipe_in string|data.RecipePrototype The recipe to modify.
---@param ingredient_name string Name of the ingredient to modify.
---@param modifiers table List of properties to override, e.g: `{amount=1}`
function fds_recipe.modify_ingredient(recipe_in, ingredient_name, modifiers)
	assert(type(modifiers) == "table")
	local recipe, recipe_name = find_recipe(recipe_in)
	local _,ingredient = fds_recipe.get_ingredient(recipe_in, ingredient_name)
	assert(ingredient or not FDS_ASSERT, string.format("fds_recipe.modify_ingredient: recipe `%s` does not have ingredient `%s`.", recipe_name, ingredient_name))
	if ingredient then
		for key,val in pairs(modifiers) do
			ingredient[key] = val
		end
	end
end

---Scales the properties of a recipe's ingredient.
---Does nothing if the property is not already defined.
---
---**Example:**
---```lua
---local frep = require("__fdsl__.lib.recipe")
---frep.scale_ingredient("electronic-circuit", "copper-cable", {amount=2}) -- Changes copper cable cost from 3 to 6
---frep.scale_ingredient("light-oil-cracking", "light-oil", {minimum_temperature=0.5}) -- Does nothing
---```
---@param recipe_in any
---@param ingredient_name any
---@param scalars any
function fds_recipe.scale_ingredient(recipe_in, ingredient_name, scalars)
	local _,ingredient = fds_recipe.get_ingredient(recipe_in, ingredient_name)
	if ingredient then
		if type(scalars) == "number" then
			if ingredient.amount then
				ingredient.amount = ingredient.amount * scalars
			end
		else
			for key,scalar in pairs(scalars) do
				fds_assert.ensure(type(scalar) == "number", "fds_recipe.scale_ingredient: scalar `%s` is not a number.", key)
				if type(ingredient[key]) == "number" then
					ingredient[key] = ingredient[key] * scalar
				end
			end
		end
	end
end

function fds_recipe.scale_ingredients(recipe_in, scalars)
	local recipe, recipe_name = find_recipe(recipe_in)
	if recipe and recipe.ingredients then
		for key,scalar in pairs(scalars) do
			fds_assert.ensure(type(scalar) == "number", "fds_recipe.scale_ingredients: scalar `%s` is not a number.", key)
			for _,ingredient in pairs(recipe.ingredients) do
				if type(ingredient[key]) == "number" then
					ingredient[key] = ingredient[key] * scalar
				end
			end
		end
	end
end

---Replaces the existing ingredient for a recipe with a new one. Does nothing if the old ingredient does not exist.
---If you want the new ingredient to still be added if the old ingredient does not exist, call `remove_ingredient` followed by `add_ingredient`.
---@param recipe_in string|data.RecipePrototype The recipe to modify.
---@param old_ingredient_name string Name of the old ingredient to replace.
---@param new_ingredient string|data.IngredientPrototype Either the name of the new ingredient, or an entirely new ingredient definition. e.g: `"iron-plate"` or `{type="item", name="copper-plate", amount=1}`
---@param no_combine boolean? If true, then will do nothing if the new ingredient already exists.
---@return boolean success
function fds_recipe.replace_ingredient(recipe_in, old_ingredient_name, new_ingredient, no_combine)
	local recipe, recipe_name = find_recipe(recipe_in)
	assert(recipe or not FDS_ASSERT, string.format("fds_recipe.replace_ingredient: recipe `%s` does not exist.", recipe_name))
	if recipe then
		local old_index,old_ingredient = fds_recipe.get_ingredient(recipe_in, old_ingredient_name)
		assert(not FDS_ASSERT or (type(old_ingredient) == "table" and old_index ~= nil), string.format("fds_recipe.replace_ingredient: recipe `%s` does not have ingredient `%s`.", recipe_name, old_ingredient_name))
		
		if old_index and old_ingredient then
			local is_full_replace = type(new_ingredient) == "table"
			local _,conflict = fds_recipe.get_ingredient(recipe_in, is_full_replace and new_ingredient.name or new_ingredient)

			if conflict then
				if no_combine ~= true then
					conflict.amount = conflict.amount + (is_full_replace and new_ingredient.amount or old_ingredient.amount)
					table.remove(recipe.ingredients, old_index)
					return true
				end
			else
				if is_full_replace then
					recipe.ingredients[old_index] = new_ingredient
				else
					old_ingredient.name = new_ingredient
				end
				return true
			end
		end
	end
	return false
end

---Splits the old ingredient into the new set of ingredients.
---@param recipe_in string|data.RecipePrototype The recipe to modify.
---@param old_ingredient_name string Name of the ingredient to split.
---@param new_ingredients string[]|table<string,number> List of new ingredients, optionally with split amount. The old ingredient CAN be included. e.g. `{["iron-plate"]=0.5, ["copper-plate"]=0.5}`.
---Split amount is not a weight, but instead a scale on the ingredient amount.
---@param no_combine boolean?
function fds_recipe.split_ingredient(recipe_in, old_ingredient_name, new_ingredients, no_combine)
	local recipe, recipe_name = find_recipe(recipe_in)
	assert(recipe or not FDS_ASSERT, string.format("fds_recipe.split_ingredient: recipe `%s` does not exist.", recipe_name))
	if recipe then
		local old_index,old_ingredient = fds_recipe.get_ingredient(recipe_in, old_ingredient_name)
		if old_index and old_ingredient then
			-- Deepcopy
			old_ingredient = util.table.deepcopy(old_ingredient)

			local default_split_factor = 1 / table_size(new_ingredients)
			local default_split_amount = math.ceil(default_split_factor * old_ingredient.amount)
			local old_unused = true
			local insert_index = old_index + 1
			for split_key,split_value in pairs(new_ingredients) do
				-- Get the split amount if the split factor is specified for this ingredient
				-- Otherwise, use the default split amount
				local has_split_factor = (type(split_key) == "string" and type(split_value) == "number")
				local split_amount = has_split_factor and math.ceil(split_value * old_ingredient.amount) or default_split_amount

				-- Add the split amount to the recipe, either by combining with existing ingredients or adding to the recipe
				local new_ingredient_name = has_split_factor and split_key or split_value
				fds_assert.ensure(type(new_ingredient_name) == "string")
				local _,conflict = fds_recipe.get_ingredient(recipe_in, new_ingredient_name)
				if conflict then
					if new_ingredient_name == old_ingredient_name then
						old_unused = false
						conflict.amount = split_amount
						-- Don't increment insert_index in this case
					else
						assert(no_combine == false)
						conflict.amount = conflict.amount + split_amount
						insert_index = insert_index + 1
					end
				else
					local new_ingredient_prototype = util.table.deepcopy(old_ingredient)
					new_ingredient_prototype.name = new_ingredient_name
					new_ingredient_prototype.amount = split_amount
					table.insert(recipe.ingredients, insert_index, new_ingredient_prototype)
					insert_index = insert_index + 1
				end
			end

			-- Remove the old ingredient after we're done copying it
			if old_unused then
				table.remove(recipe.ingredients, old_index)
			end
		end
	end
end

---Removes the provided ingredient from the given recipe.
---@param recipe_in string|data.RecipePrototype The recipe to modify.
---@param ingredient_name string Name of the ingredient to remove.
---@return boolean success Returns true if the ingredieent was found and removed.
function fds_recipe.remove_ingredient(recipe_in, ingredient_name)
	local recipe, recipe_name = find_recipe(recipe_in)
	assert(recipe or not FDS_ASSERT, string.format("fds_recipe.remove_ingredient: recipe `%s` does not exist.", recipe_name))
	if recipe then
		for i,ingredient in pairs(recipe.ingredients) do
			if ingredient.name == ingredient_name then
				table.remove(recipe.ingredients, i)
				return true
			end
		end
		assert(not FDS_ASSERT, string.format("fds_recipe.remove_ingredient: recipe `%s` does not have ingredient `%s`", recipe_name, ingredient_name))
	end
	return false
end

-------------------------------------------------------------------------- Results
---@section results

---Internal function to merge the second result into the first result, summing their output.
---NOTE: Currently does not account for probability.
---@param target_result data.ItemProductPrototype|data.FluidProductPrototype
---@param merge_result data.ItemProductPrototype|data.FluidProductPrototype
---@private
local function combine_results(target_result, merge_result)
	local has_minmax = target_result.amount_min or target_result.amount_max or merge_result.amount_min or merge_result.amount_max
	if has_minmax then
		target_result.amount_min = (target_result.amount_min or target_result.amount or 0) + (merge_result.amount_min or merge_result.amount or 0)
		target_result.amount_max = (target_result.amount_max or target_result.amount or 0) + (merge_result.amount_max or merge_result.amount or 0)
		target_result.amount = nil
	else
		target_result.amount = (target_result.amount or 0) + (merge_result.amount or 0)
	end
end

---Gets the requested recipe result, if it exists.
---NOTE: The result is returned in `name,object` format.
---
---**Examples:**
---```lua
---local frep = require("__fdsl__.lib.recipe")
---local result_name,result = frep.get_result("advanced-oil-processing", "light-oil")
---log(serpent.block(result))
---```
---@param recipe_in string|data.RecipePrototype? The recipe or name of the recipe to search.
---@param result_id string|integer Name or index of the result to find.
---@return integer|nil result_index Index of the result in recipe.results.
---@return data.FluidProductPrototype|data.ItemProductPrototype? result_prototype The result prototype, if it exists.
function fds_recipe.get_result(recipe_in, result_id)
	local recipe,_ = find_recipe(recipe_in)
	if recipe then
		if recipe.results == nil then
			return nil
		end
		if type(result_id) == "number" then
			return result_id,recipe.results[result_id]
		end
		for index,result in pairs(recipe.results or {}) do
			if result.name == result_id then
				return index,result
			end
		end
	end
	return nil
end

-- Adds the provided result to the given recipe.
--  recipe_in (RecipeID string OR table): Name of the recipe, (eg "iron-gear-wheel") or the recipe itself. Nothing happens if the recipe is not defined. Will assert if FDS_ASSERT is true.
--  new_result (ResultPrototype table): ResultPrototype to add.
--  allow_combine (optional, boolean): If false, will assert if a conflicting result exists.
--  new_index (optional, int): If set and new_result is unique, inserts the result at this index.
---Adds the provided result to the given recipe.
---@param recipe_in string|data.RecipePrototype Recipe to modify.
---@param new_result string|data.ItemProductPrototype|data.FluidProductPrototype
---@param allow_combine boolean? If false, will assert if a conflicting result exists.
---@param new_index integer?
---@return boolean|table
function fds_recipe.add_result(recipe_in, new_result, allow_combine, new_index)
	assert(type(new_result) == "table", string.format("fds_recipe.add_result: new_result must be an ResultPrototype"))
	local recipe, recipe_name = find_recipe(recipe_in)
	if recipe then
		local _,conflict = fds_recipe.get_result(recipe_name, new_result.name)
		if conflict then
			assert(allow_combine ~= false, string.format("fds_recipe.add_result: recipe `%s` has a conflicting result `%s` that already exists", recipe_name, conflict.name))
			conflict.amount = conflict.amount + new_result.amount
		else
			if type(new_index) == "number" then
				table.insert(recipe.results, new_index, new_result)
			else
				table.insert(recipe.results, new_result)
			end
			return true
		end
		return conflict
	end
	return false
end

-- Changes a set of properties on the given result of a recipe.
--  recipe_in (RecipeID string OR table): Name of the recipe or the recipe itself.
--  result_name (ItemID or FluidID string): Name of the result.
--  modifiers (dictionary of ProductPrototype values): Map of values to change. e.g. {amount=0, amount_min=0, amount_max=10}
---Changes a set of properties on the given result of a recipe.
---@param recipe_in string|data.RecipePrototype
---@param result_name string
---@param modifiers any
---@return (data.FluidProductPrototype|data.ItemProductPrototype)?
function fds_recipe.modify_result(recipe, result_name, modifiers)
	assert(type(modifiers) == "table")
	local found_recipe, recipe_name = find_recipe(recipe)
	local _,result = fds_recipe.get_result(found_recipe, result_name)
	if result then
		for key,val in pairs(modifiers) do
			result[key] = val
		end
	end
	return result
end

---Scales the set of properties on the given result of a recipe.
---@param recipe_in string|data.RecipePrototype?
---@param result_name string
---@param scalars number|table<string,number>
---@return data.FluidProductPrototype|data.ItemProductPrototype|nil
function fds_recipe.scale_result(recipe_in, result_name, scalars)
	local _,result = fds_recipe.get_result(recipe_in, result_name)
	if result then
		if type(scalars) == "number" then
			if result.independent_probability then
				local scaled_probability = result.independent_probability * scalars
				if scaled_probability == 1 then
					result.independent_probability = nil
					return result
				elseif scaled_probability < 1 then
					result.independent_probability = scaled_probability
					return result
				end
			end
			for _,key in pairs({"amount", "amount-min", "amount-max"}) do
				if type(result[key]) == "number" then
					result[key] = result[key] * scalars
				end
			end
		else
			for key,scalar in pairs(scalars) do
				assert(type(scalar) == "number")
				assert(type(result[key]) == "number")
				if result[key] then
					result[key] = result[key] * scalar
				end
			end
		end
		return result
	end
	return nil
end

---Replaces the given result of a recipe with a new result.
---You can either replace the item without modifying the other properties, or specify an entirely new result definition.
---
---**Example:**
---```
---local frep = require("__fdsl__.lib.recipe")
---frep.replace_result("advanced-oil-processing", "petroleum-gas", "steam")
---frep.replace_result("kovarex-enrichment-process", "uranium-235", {type="item", name="fish", amount=100})
---```
---@param recipe string|data.RecipePrototype?
---@param old_result_name string Name of result to replace (eg "iron-plate")
---@param new_result string|data.ItemProductPrototype|data.FluidProductPrototype Result to replace with. If an ResultPrototype is provided, replaces the whole thing. If a string, changes the result name.
---@param no_combine boolean? If true, will abort if an existing result conflicts with new_result.
---@return data.ProductPrototype?
function fds_recipe.replace_result(recipe, old_result_name, new_result, no_combine)
	recipe = find_recipe(recipe)
	if recipe and recipe.results then
		local old_index,old_result = fds_recipe.get_result(recipe, old_result_name)
		
		if old_index and old_result then
			local result_name = type(new_result) == "string" and new_result or new_result.name
			local _,conflict = fds_recipe.get_result(recipe, result_name)
			
			if conflict then
				if no_combine == true then
					return nil
				end

				if type(new_result) == "table" then
					combine_results(conflict, new_result)
				else
					combine_results(conflict, old_result)
				end
				table.remove(recipe.results, old_index)
				return conflict
			else
				if type(new_result) == "table" then
					recipe.results[old_index] = new_result
					return new_result
				else
					assert(type(new_result) == "string")
					old_result.name = new_result
					return old_result
				end
			end
		end
	end
end

---Change the order of the provided result from the given recipe.
---@param recipe data.RecipePrototype|string? The recipe to modify.
---@param result_name string The result to reorder.
---@param new_index integer The new index, clamped to [1,#recipe.results].
function fds_recipe.reorder_result(recipe, result_name, new_index)
	recipe = find_recipe(recipe)
	if recipe and recipe.results then
		if new_index < 1 then
			new_index = 1
		elseif new_index > #recipe.results then
			-- Clamp the index
			new_index = #recipe.results
		end

		for i,result in pairs(recipe.results) do
			if result.name == result_name then
				if new_index == i then
					-- Index already matches
					return true
				end

				table.insert(recipe.results, new_index, result)
				if new_index <= i then
					table.remove(recipe.results, i + 1)
				end
				return true
			end
		end
	end
	return false
end

---Removes the provided result from the given recipe.
---@param recipe_in string Name of the recipe (eg "iron-gear-wheel"). Nothing happens if the recipe is not defined. Will assert if FDS_ASSERT is true.
---@param result_name string Name of the result to remove.
function fds_recipe.remove_result(recipe_in, result_name)
	local recipe, recipe_name = find_recipe(recipe_in)
	assert(recipe or not FDS_ASSERT, string.format("fds_recipe.remove_result: recipe `%s` does not exist.", recipe_name))
	if recipe then
		for i,result in pairs(recipe.results) do
			if result.name == result_name then
				table.remove(recipe.results, i)
				return true
			end
		end
		assert(not FDS_ASSERT, "fds_recipe.remove_result: recipe `%s` does not have result `%s`", recipe_name, result_name)
	end
	return false
end

-------------------------------------------------------------------------- Result probability
---@section probability

---Gets all shared probability ranges that do not yield any results.
---@param recipe_in table|string Name of the recipe, or the RecipePrototype itself.
---@return table|nil unused_ranges Ranges that are free for other results to be added to.
function fds_recipe.get_unused_shared_probability(recipe_in)
	local recipe,_ = find_recipe(recipe_in)
	if recipe then
		local unused_ranges = {{min=0.0, max=1.0}}
		local new_ranges = {}
		for _,result in pairs(recipe.results or {}) do
			if result.shared_probability then
				::restart::
				for i=1,#unused_ranges do
					local range = unused_ranges[i]
					-- Subtract any intersection
					if result.shared_probability.max > range.min + 1e-6 and result.shared_probability.min < range.max - 1e-6 then
						local union = {
							min=math.max(result.shared_probability.min, range.min),
							max=math.min(result.shared_probability.max, range.max),
						}
						if union.max - union.min <= 0 then goto continue end
						if union.min - 1e-6 > range.min then
							table.insert(unused_ranges, {min=range.min, max=union.min})
						end
						if union.max + 1e-6 < range.max then
							table.insert(unused_ranges, {min=union.max, max=range.max})
						end
						table.remove(unused_ranges, i)
						goto restart
					end
					::continue::
				end
			end
		end
		local total = 0
		for _,range in pairs(unused_ranges) do
			total = total + (range.max - range.min)
		end
		unused_ranges.total = total
		return unused_ranges
	end
	return nil
end

---Defragment the shared probability ranges to increase the amount of contiguous probability space.
---Biases everything to start at 0, and will not break any overlaps of shared probability ranges between results.
---@param recipe_in string|table The recipe to defragment, if it has shared probabilities.
---@param in_unused_ranges nil|table Pre-calculated unused ranges (from get_unused_shared_probability).
function fds_recipe.optimize_shared_probability(recipe_in, in_unused_ranges)
	local recipe,_ = find_recipe(recipe_in)
	if recipe then
		local unused_ranges = in_unused_ranges or fds_recipe.get_unused_shared_probability(recipe)
		assert(unused_ranges)
		-- TODO: Could be optimized further by walking the results and ranges in a shared loop, accumulating the amount of shift needed as we go
		if unused_ranges.total > 0 and unused_ranges.total < 1 then
			for i=#unused_ranges,1,-1 do
				local range = unused_ranges[i]
				local range_size = range.max - range.min
				for _,result in pairs(recipe.results) do
					if result.shared_probability and result.shared_probability.min >= range.max then
						result.shared_probability.min = result.shared_probability.min - range_size
						result.shared_probability.max = result.shared_probability.min - range_size
					end
				end
			end
		end
	end
end

---Add a shared probability result with the given total probability.
---Best practice is to remove unwanted results with shared probability before adding new ones.
---@param recipe_in data.RecipeName|data.RecipePrototype The recipe to modify.
---@param result_to_add data.ProductPrototype The result prototype to add, excluding the shared_probability.
---@param probability number The size of the probability range for the new result (max - min).
---@param allow_optimizing boolean? (default=true) Auto-optimize probabilities if the result CAN be added, but the range is too fragmented.
---@param index integer? Index within results to insert the new ingredient.
---@return table? shared_probability The shared probability range of the recipe added, if successful.
function fds_recipe.add_shared_probability_result(recipe_in, result_to_add, probability, allow_optimizing, index)
	assert(probability > 0 and probability < 1)
	local recipe,_ = find_recipe(recipe_in)
	if recipe then
		local unused_ranges = fds_recipe.get_unused_shared_probability(recipe)
		assert(unused_ranges)
		if unused_ranges.total < probability - 1e-6 then
			return nil
		end
		local best_range_index = nil
		local best_range_size = 1
		for i,range in ipairs(unused_ranges) do
			local range_size = range.max - range.min
			-- Prefer filling smaller ranges
			if range_size >= probability - 1e-6 and range_size < best_range_size then
				best_range_index = i
				best_range_size = range_size
			end
		end
		local range_start = nil
		if best_range_index then
			range_start = unused_ranges[best_range_index].min
		elseif allow_optimizing ~= false then
			fds_recipe.optimize_shared_probability(recipe, unused_ranges)
			range_start = 1 - unused_ranges.total
		end
		if range_start then
			local new_result = util.table.deepcopy(result_to_add)
			new_result.shared_probability = {
				min = range_start,
				max = range_start + probability
			}
			if index then
				table.insert(recipe.results, index, new_result)
			else
				table.insert(recipe.results, new_result)
			end
			return new_result.shared_probability
		end
	end
	return nil
end

---Add or subtract probability from the given result. Results with 0 probability are removed.
---@param recipe_in data.RecipeName|data.RecipePrototype  Name of the recipe to modify.
---@param result_id string|integer Name or index of the result to modify.
---@param probability_to_add number Amount to increase probability (or decrease if negative).
---@return number? new_probability Probability of the result, if it existed.
function fds_recipe.add_result_probability(recipe_in, result_id, probability_to_add)
	local recipe,_ = find_recipe(recipe_in)
	local result_index,result = fds_recipe.get_result(recipe, result_id)
	if recipe and result_index then
		assert(result)
		local old_shared = result.shared_probability and (result.shared_probability.max - result.shared_probability.min) or 1
		local old_probability = (result.independent_probability or 1) * old_shared
		local final_probability = old_probability + probability_to_add

		-- Make sure probability is still (0,1)
		if final_probability <= 0 then
			table.remove(recipe.results, result_index)
			return 0
		elseif final_probability >= 1 then
			if result.independent_probability then
				result.independent_probability = nil
			end
			if result.shared_probability then
				result.shared_probability = nil
			end
			return 1
		end

		if not result.shared_probability then
			result.independent_probability = final_probability
		else
			-- Prioritize changing independent probability
			if result.independent_probability then
				result.independent_probability = result.independent_probability * (final_probability / old_probability)
				if result.independent_probability >= 1 then
					result.independent_probability = nil
				end
			end
			if probability_to_add < 0 or final_probability > old_shared + 1e-6 then
				-- Changing max is prioritized
				result.shared_probability.max = result.shared_probability.min + final_probability
				if result.shared_probability.max > 1 then
					result.shared_probability = {
						min = 1 - final_probability,
						max = 1
					}
				end
			end
		end
		return final_probability
	end
end

-------------------------------------------------------------------------- Shared
---@section shared

---comment
---@param recipe_in any
---@param property_name any
---@return unknown|nil
function fds_recipe.get_surface_condition(recipe_in, property_name)
	local recipe = find_recipe(recipe_in)
	return recipe and fds_shared.get_surface_condition(recipe, property_name) or nil
end

function fds_recipe.set_surface_condition(recipe_in, new_property)
	local recipe = find_recipe(recipe_in)
	if recipe then
		fds_shared.set_surface_condition(recipe, new_property)
	end
end

function fds_recipe.remove_surface_condition(recipe_in, property_name)
	local recipe = find_recipe(recipe_in)
	if recipe then
		return fds_shared.remove_surface_condition(recipe, property_name)
	end
	return false
end

--------------------------------------------------------------------------

return fds_recipe
