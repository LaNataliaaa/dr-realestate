local QBCore = exports['qb-core']:GetCoreObject()

-- ============================================================
-- Utilidades
-- ============================================================
local function GetPlayerCitizenId(src)
    local Player = QBCore.Functions.GetPlayer(src)
    return Player and Player.PlayerData.citizenid or nil
end

local function GetCurrentPhaseIndex(propertyType, currentPhase)
    local phases = Config.PropertyTypes[propertyType]
    if not phases then return nil end
    for i, phase in ipairs(phases.constructionPhases) do
        if phase == currentPhase then return i end
    end
    return nil
end

-- ============================================================
-- Callback: Estado de construcción
-- ============================================================
lib.callback.register('dr-realestate:server:getConstructionStatus', function(source, propertyId)
    local citizenid = GetPlayerCitizenId(source)
    if not citizenid then return nil end

    local prop = MySQL.single.await(
        'SELECT * FROM dr_properties WHERE id = ? AND owner_citizenid = ? AND is_complete = 0',
        { propertyId, citizenid }
    )
    if not prop then return nil end

    local materials = MySQL.query.await(
        'SELECT * FROM dr_property_materials WHERE property_id = ?',
        { propertyId }
    )

    local typeData = Config.PropertyTypes[prop.property_type]
    local phaseData = Config.ConstructionPhases[prop.construction_phase]

    return {
        property = prop,
        materials = materials or {},
        phaseInfo = phaseData,
        typeInfo = typeData,
        totalPhases = typeData and #typeData.constructionPhases or 0,
        currentPhaseIndex = GetCurrentPhaseIndex(prop.property_type, prop.construction_phase),
    }
end)

-- ============================================================
-- Callback: Entregar materiales
-- ============================================================
lib.callback.register('dr-realestate:server:deliverMaterials', function(source, propertyId, materialName, quantity)
    local src = source
    local citizenid = GetPlayerCitizenId(src)
    if not citizenid then return { success = false, message = 'Error de identificación.' } end

    local prop = MySQL.single.await(
        'SELECT * FROM dr_properties WHERE id = ? AND owner_citizenid = ? AND is_complete = 0',
        { propertyId, citizenid }
    )
    if not prop then return { success = false, message = 'Propiedad no encontrada o ya está terminada.' } end

    -- Verificar que el material es necesario para la fase actual
    local matRecord = MySQL.single.await(
        'SELECT * FROM dr_property_materials WHERE property_id = ? AND material_name = ?',
        { propertyId, materialName }
    )
    if not matRecord then return { success = false, message = 'Este material no se necesita en la fase actual.' } end

    local remaining = matRecord.required_qty - matRecord.delivered_qty
    if remaining <= 0 then return { success = false, message = 'Ya se ha entregado todo el ' .. (Config.Materials[materialName] and Config.Materials[materialName].label or materialName) .. ' necesario.' } end

    -- Limitar cantidad a lo que falta
    local toDeliver = math.min(quantity, remaining)

    -- Verificar que el jugador tiene el item
    local Player = QBCore.Functions.GetPlayer(src)
    local item = Player.Functions.GetItemByName(materialName)
    if not item or item.amount < toDeliver then
        return { success = false, message = 'No tienes suficiente ' .. (Config.Materials[materialName] and Config.Materials[materialName].label or materialName) .. '. Necesitas ' .. toDeliver .. ' unidades.' }
    end

    -- Quitar items del inventario
    Player.Functions.RemoveItem(materialName, toDeliver)
    TriggerClientEvent('inventory:client:ItemBox', src, QBCore.Shared.Items[materialName], 'remove', toDeliver)

    -- Actualizar materiales entregados
    MySQL.update.await(
        'UPDATE dr_property_materials SET delivered_qty = delivered_qty + ? WHERE property_id = ? AND material_name = ?',
        { toDeliver, propertyId, materialName }
    )

    -- Actualizar materiales usados en JSON
    local currentMats = prop.materials_used and json.decode(prop.materials_used) or {}
    currentMats[materialName] = (currentMats[materialName] or 0) + toDeliver
    MySQL.update.await(
        'UPDATE dr_properties SET materials_used = ? WHERE id = ?',
        { json.encode(currentMats), propertyId }
    )

    local matLabel = Config.Materials[materialName] and Config.Materials[materialName].label or materialName
    return {
        success = true,
        message = 'Entregados ' .. toDeliver .. 'x ' .. matLabel .. '. (' .. (matRecord.delivered_qty + toDeliver) .. '/' .. matRecord.required_qty .. ')',
        delivered = toDeliver,
    }
end)

-- ============================================================
-- Callback: Avanzar construcción
-- ============================================================
lib.callback.register('dr-realestate:server:advanceConstruction', function(source, propertyId)
    local citizenid = GetPlayerCitizenId(source)
    if not citizenid then return { success = false, message = 'Error de identificación.' } end

    local prop = MySQL.single.await(
        'SELECT * FROM dr_properties WHERE id = ? AND owner_citizenid = ? AND is_complete = 0',
        { propertyId, citizenid }
    )
    if not prop then return { success = false, message = 'Propiedad no encontrada o ya está terminada.' } end

    -- Verificar que todos los materiales de la fase actual están entregados
    local materials = MySQL.query.await(
        'SELECT * FROM dr_property_materials WHERE property_id = ?',
        { propertyId }
    )

    for _, mat in ipairs(materials or {}) do
        if mat.delivered_qty < mat.required_qty then
            local matLabel = Config.Materials[mat.material_name] and Config.Materials[mat.material_name].label or mat.material_name
            return {
                success = false,
                message = 'Faltan materiales: ' .. matLabel .. ' (' .. mat.delivered_qty .. '/' .. mat.required_qty .. ')'
            }
        end
    end

    local typeData = Config.PropertyTypes[prop.property_type]
    if not typeData then return { success = false, message = 'Error de configuración.' } end

    local currentIndex = GetCurrentPhaseIndex(prop.property_type, prop.construction_phase)
    if not currentIndex then return { success = false, message = 'Error en fase de construcción.' } end

    local phaseData = Config.ConstructionPhases[prop.construction_phase]
    local newProgress = math.min(prop.construction_progress + (phaseData and phaseData.progressPercent or 15), 100)

    -- ¿Hay siguiente fase?
    local nextIndex = currentIndex + 1
    if nextIndex <= #typeData.constructionPhases then
        local nextPhase = typeData.constructionPhases[nextIndex]
        local nextPhaseData = Config.ConstructionPhases[nextPhase]

        -- Limpiar materiales viejos e insertar nuevos
        MySQL.update.await('DELETE FROM dr_property_materials WHERE property_id = ?', { propertyId })
        if nextPhaseData and nextPhaseData.materialRequirements then
            for mat, qty in pairs(nextPhaseData.materialRequirements) do
                MySQL.insert.await(
                    'INSERT INTO dr_property_materials (property_id, material_name, required_qty, delivered_qty) VALUES (?, ?, ?, 0)',
                    { propertyId, mat, qty }
                )
            end
        end

        MySQL.update.await(
            'UPDATE dr_properties SET construction_phase = ?, construction_progress = ? WHERE id = ?',
            { nextPhase, newProgress, propertyId }
        )

        local nextLabel = nextPhaseData and nextPhaseData.label or nextPhase
        return {
            success = true,
            message = 'Fase completada. Nueva fase: ' .. nextLabel .. ' (' .. newProgress .. '%)',
            completed = false,
            newPhase = nextPhase,
            progress = newProgress,
        }
    else
        -- Construcción terminada
        MySQL.update.await(
            'UPDATE dr_properties SET is_complete = 1, construction_progress = 100, `condition` = 100 WHERE id = ?',
            { propertyId }
        )
        MySQL.update.await('DELETE FROM dr_property_materials WHERE property_id = ?', { propertyId })

        return {
            success = true,
            message = '¡Construcción terminada! Tu propiedad está lista.',
            completed = true,
            progress = 100,
        }
    end
end)

-- ============================================================
-- Callback: Obtener obras en curso del jugador
-- ============================================================
lib.callback.register('dr-realestate:server:getMyConstructions', function(source)
    local citizenid = GetPlayerCitizenId(source)
    if not citizenid then return {} end
    local result = MySQL.query.await(
        'SELECT p.*, z.zone_name FROM dr_properties p JOIN dr_construction_zones z ON p.zone = z.id WHERE p.owner_citizenid = ? AND p.is_complete = 0 ORDER BY p.created_at DESC',
        { citizenid }
    )
    return result or {}
end)

-- ============================================================
-- Thread: Avance automático de construcción cuando hay materiales
-- ============================================================
CreateThread(function()
    while true do
        Wait(1000 * 60 * 5) -- Cada 5 minutos

        local props = MySQL.query.await(
            'SELECT p.* FROM dr_properties p WHERE p.is_complete = 0'
        )
        if props then
            for _, prop in ipairs(props) do
                local materials = MySQL.query.await(
                    'SELECT * FROM dr_property_materials WHERE property_id = ?',
                    { prop.id }
                )
                local allDelivered = true
                if materials and #materials > 0 then
                    for _, mat in ipairs(materials) do
                        if mat.delivered_qty < mat.required_qty then
                            allDelivered = false
                            break
                        end
                    end
                else
                    allDelivered = false
                end

                if allDelivered then
                    local typeData = Config.PropertyTypes[prop.property_type]
                    if typeData then
                        local currentIndex = GetCurrentPhaseIndex(prop.property_type, prop.construction_phase)
                        if currentIndex then
                            local phaseData = Config.ConstructionPhases[prop.construction_phase]
                            local newProgress = math.min(prop.construction_progress + (phaseData and phaseData.progressPercent or 15), 100)
                            local nextIndex = currentIndex + 1

                            if nextIndex <= #typeData.constructionPhases then
                                local nextPhase = typeData.constructionPhases[nextIndex]
                                local nextPhaseData = Config.ConstructionPhases[nextPhase]

                                MySQL.update.await('DELETE FROM dr_property_materials WHERE property_id = ?', { prop.id })
                                if nextPhaseData and nextPhaseData.materialRequirements then
                                    for mat, qty in pairs(nextPhaseData.materialRequirements) do
                                        MySQL.insert.await(
                                            'INSERT INTO dr_property_materials (property_id, material_name, required_qty, delivered_qty) VALUES (?, ?, ?, 0)',
                                            { prop.id, mat, qty }
                                        )
                                    end
                                end

                                MySQL.update.await(
                                    'UPDATE dr_properties SET construction_phase = ?, construction_progress = ? WHERE id = ?',
                                    { nextPhase, newProgress, prop.id }
                                )
                            else
                                MySQL.update.await(
                                    'UPDATE dr_properties SET is_complete = 1, construction_progress = 100, `condition` = 100 WHERE id = ?',
                                    { prop.id }
                                )
                                MySQL.update.await('DELETE FROM dr_property_materials WHERE property_id = ?', { prop.id })

                                -- Notificar al dueño si está online
                                local owner = QBCore.Functions.GetPlayerByCitizenId(prop.owner_citizenid)
                                if owner then
                                    TriggerClientEvent('ox_lib:notify', owner.PlayerData.source, {
                                        title = 'Inmobiliaria',
                                        description = '¡Tu propiedad "' .. prop.name .. '" ha sido terminada!',
                                        type = 'success',
                                    })
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end)
