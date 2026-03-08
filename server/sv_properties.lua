local QBCore = exports['qb-core']:GetCoreObject()
local Properties = {}

-- ============================================================
-- Cargar propiedades al iniciar el recurso
-- ============================================================
local function LoadProperties()
    local result = MySQL.query.await('SELECT p.*, z.zone_name, z.land_value_multiplier, z.demand_multiplier FROM dr_properties p JOIN dr_construction_zones z ON p.zone = z.id')
    Properties = {}
    if result then
        for _, row in ipairs(result) do
            Properties[row.id] = row
        end
    end
    print('^2[dr-realestate]^0 Cargadas ' .. (result and #result or 0) .. ' propiedades.')
end

AddEventHandler('onResourceStart', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    LoadProperties()
end)

-- ============================================================
-- Utilidades
-- ============================================================
local function GetPlayerCitizenId(src)
    local Player = QBCore.Functions.GetPlayer(src)
    return Player and Player.PlayerData.citizenid or nil
end

local function CountPlayerProperties(citizenid)
    local result = MySQL.scalar.await('SELECT COUNT(*) FROM dr_properties WHERE owner_citizenid = ?', { citizenid })
    return result or 0
end

local function CalculateMarketValue(property_type, zone_id, condition)
    local typeData = Config.PropertyTypes[property_type]
    if not typeData then return 0 end
    local zone = nil
    for _, z in ipairs(Config.Zones) do
        if z.id == zone_id then zone = z break end
    end
    if not zone then return typeData.basePrice end
    local baseValue = typeData.basePrice * zone.landValue * zone.demand
    local conditionMultiplier = (condition or 100) / 100
    return math.floor(baseValue * conditionMultiplier)
end

-- ============================================================
-- Callback: Comprar terreno en una zona
-- ============================================================
lib.callback.register('dr-realestate:server:purchaseLand', function(source, zoneId, propertyType)
    local src = source
    local citizenid = GetPlayerCitizenId(src)
    if not citizenid then return { success = false, message = 'No se pudo identificar al jugador.' } end

    local Player = QBCore.Functions.GetPlayer(src)
    local typeData = Config.PropertyTypes[propertyType]
    if not typeData then return { success = false, message = 'Tipo de propiedad no válido.' } end

    -- Verificar límite de propiedades
    local count = CountPlayerProperties(citizenid)
    if count >= Config.MarketConfig.maxPropertiesPerPlayer then
        return { success = false, message = 'Has alcanzado el límite de ' .. Config.MarketConfig.maxPropertiesPerPlayer .. ' propiedades.' }
    end

    -- Verificar zona
    local zoneData = MySQL.single.await('SELECT * FROM dr_construction_zones WHERE id = ?', { zoneId })
    if not zoneData then return { success = false, message = 'Zona no encontrada.' } end
    if zoneData.current_properties >= zoneData.max_properties then
        return { success = false, message = 'No hay parcelas disponibles en esta zona.' }
    end

    -- Calcular precio del terreno
    local landPrice = math.floor(typeData.basePrice * 0.3 * zoneData.land_value_multiplier)
    local tax = math.floor(landPrice * Config.MarketConfig.taxRate)
    local totalCost = landPrice + tax

    if Player.PlayerData.money.bank < totalCost then
        return { success = false, message = 'No tienes suficiente dinero en el banco. Necesitas $' .. totalCost }
    end

    -- Cobrar
    Player.Functions.RemoveMoney('bank', totalCost, 'compra-terreno-inmobiliaria')

    -- Generar coordenadas dentro de la zona
    local zoneCoords = json.decode(zoneData.coords)
    local offsetX = math.random(-50, 50)
    local offsetY = math.random(-50, 50)
    local propCoords = json.encode({
        x = zoneCoords.x + offsetX,
        y = zoneCoords.y + offsetY,
        z = zoneCoords.z
    })

    local propertyName = typeData.label .. ' - ' .. zoneData.zone_name .. ' #' .. (zoneData.current_properties + 1)

    -- Insertar propiedad
    local insertId = MySQL.insert.await(
        'INSERT INTO dr_properties (owner_citizenid, property_type, name, zone, coords, construction_phase, market_value) VALUES (?, ?, ?, ?, ?, ?, ?)',
        { citizenid, propertyType, propertyName, zoneId, propCoords, 'foundation', CalculateMarketValue(propertyType, zoneId, 100) }
    )

    -- Crear registros de materiales para la primera fase
    local firstPhase = typeData.constructionPhases[1]
    local phaseData = Config.ConstructionPhases[firstPhase]
    if phaseData and phaseData.materialRequirements then
        for mat, qty in pairs(phaseData.materialRequirements) do
            MySQL.insert.await(
                'INSERT INTO dr_property_materials (property_id, material_name, required_qty, delivered_qty) VALUES (?, ?, ?, 0)',
                { insertId, mat, qty }
            )
        end
    end

    -- Actualizar contador de zona
    MySQL.update.await('UPDATE dr_construction_zones SET current_properties = current_properties + 1 WHERE id = ?', { zoneId })

    -- Registrar transacción
    MySQL.insert.await(
        'INSERT INTO dr_property_transactions (property_id, buyer_citizenid, type, amount) VALUES (?, ?, ?, ?)',
        { insertId, citizenid, 'build', totalCost }
    )

    LoadProperties()

    return {
        success = true,
        message = 'Terreno comprado exitosamente en ' .. zoneData.zone_name .. '. Coste: $' .. totalCost .. ' (impuesto incluido).',
        propertyId = insertId
    }
end)

-- ============================================================
-- Callback: Obtener mis propiedades
-- ============================================================
lib.callback.register('dr-realestate:server:getMyProperties', function(source)
    local citizenid = GetPlayerCitizenId(source)
    if not citizenid then return {} end
    local result = MySQL.query.await(
        'SELECT p.*, z.zone_name FROM dr_properties p JOIN dr_construction_zones z ON p.zone = z.id WHERE p.owner_citizenid = ? ORDER BY p.created_at DESC',
        { citizenid }
    )
    return result or {}
end)

-- ============================================================
-- Callback: Detalles de una propiedad
-- ============================================================
lib.callback.register('dr-realestate:server:getPropertyDetails', function(source, propertyId)
    local citizenid = GetPlayerCitizenId(source)
    if not citizenid then return nil end

    local prop = MySQL.single.await(
        'SELECT p.*, z.zone_name, z.land_value_multiplier, z.demand_multiplier FROM dr_properties p JOIN dr_construction_zones z ON p.zone = z.id WHERE p.id = ?',
        { propertyId }
    )
    if not prop then return nil end

    local materials = MySQL.query.await(
        'SELECT * FROM dr_property_materials WHERE property_id = ?',
        { propertyId }
    )
    prop.materials = materials or {}
    return prop
end)

-- ============================================================
-- Callback: Poner en venta
-- ============================================================
lib.callback.register('dr-realestate:server:listForSale', function(source, propertyId, price)
    local citizenid = GetPlayerCitizenId(source)
    if not citizenid then return { success = false, message = 'Error de identificación.' } end

    local prop = MySQL.single.await('SELECT * FROM dr_properties WHERE id = ? AND owner_citizenid = ?', { propertyId, citizenid })
    if not prop then return { success = false, message = 'Propiedad no encontrada o no eres el dueño.' } end
    if prop.is_complete == 0 then return { success = false, message = 'La propiedad debe estar terminada para venderla.' } end
    if prop.tenant_citizenid and prop.tenant_citizenid ~= '' then return { success = false, message = 'Debes desalojar al inquilino primero.' } end

    MySQL.update.await('UPDATE dr_properties SET for_sale = 1, sale_price = ?, for_rent = 0 WHERE id = ?', { price, propertyId })
    LoadProperties()
    return { success = true, message = 'Propiedad listada en venta por $' .. price }
end)

-- ============================================================
-- Callback: Poner en alquiler
-- ============================================================
lib.callback.register('dr-realestate:server:listForRent', function(source, propertyId, price)
    local citizenid = GetPlayerCitizenId(source)
    if not citizenid then return { success = false, message = 'Error de identificación.' } end

    local prop = MySQL.single.await('SELECT * FROM dr_properties WHERE id = ? AND owner_citizenid = ?', { propertyId, citizenid })
    if not prop then return { success = false, message = 'Propiedad no encontrada o no eres el dueño.' } end
    if prop.is_complete == 0 then return { success = false, message = 'La propiedad debe estar terminada para alquilarla.' } end

    MySQL.update.await('UPDATE dr_properties SET for_rent = 1, rent_price = ?, for_sale = 0 WHERE id = ?', { price, propertyId })
    LoadProperties()
    return { success = true, message = 'Propiedad listada en alquiler por $' .. price .. '/hora' }
end)

-- ============================================================
-- Callback: Retirar del mercado
-- ============================================================
lib.callback.register('dr-realestate:server:removeFromMarket', function(source, propertyId)
    local citizenid = GetPlayerCitizenId(source)
    if not citizenid then return { success = false, message = 'Error de identificación.' } end

    local prop = MySQL.single.await('SELECT * FROM dr_properties WHERE id = ? AND owner_citizenid = ?', { propertyId, citizenid })
    if not prop then return { success = false, message = 'Propiedad no encontrada.' } end

    MySQL.update.await('UPDATE dr_properties SET for_sale = 0, for_rent = 0 WHERE id = ?', { propertyId })
    LoadProperties()
    return { success = true, message = 'Propiedad retirada del mercado.' }
end)

-- ============================================================
-- Callback: Vender propiedad (comprador)
-- ============================================================
lib.callback.register('dr-realestate:server:sellProperty', function(source, propertyId)
    local src = source
    local buyerCid = GetPlayerCitizenId(src)
    if not buyerCid then return { success = false, message = 'Error de identificación.' } end

    local count = CountPlayerProperties(buyerCid)
    if count >= Config.MarketConfig.maxPropertiesPerPlayer then
        return { success = false, message = 'Has alcanzado el límite de propiedades.' }
    end

    local prop = MySQL.single.await('SELECT * FROM dr_properties WHERE id = ? AND for_sale = 1', { propertyId })
    if not prop then return { success = false, message = 'Propiedad no disponible.' } end
    if prop.owner_citizenid == buyerCid then return { success = false, message = 'No puedes comprar tu propia propiedad.' } end

    local Buyer = QBCore.Functions.GetPlayer(src)
    if Buyer.PlayerData.money.bank < prop.sale_price then
        return { success = false, message = 'No tienes suficiente dinero. Necesitas $' .. prop.sale_price }
    end

    -- Cobrar al comprador
    Buyer.Functions.RemoveMoney('bank', prop.sale_price, 'compra-propiedad-inmobiliaria')

    -- Pagar al vendedor (menos impuestos)
    local sellerPayout = math.floor(prop.sale_price * (1 - Config.MarketConfig.taxRate))
    local SellerPlayer = QBCore.Functions.GetPlayerByCitizenId(prop.owner_citizenid)
    if SellerPlayer then
        SellerPlayer.Functions.AddMoney('bank', sellerPayout, 'venta-propiedad-inmobiliaria')
    else
        -- Offline: guardar en tabla (simplificado, se podría usar un sistema de correo)
        MySQL.update.await(
            "UPDATE players SET money = JSON_SET(money, '$.bank', JSON_EXTRACT(money, '$.bank') + ?) WHERE citizenid = ?",
            { sellerPayout, prop.owner_citizenid }
        )
    end

    -- Transferir propiedad
    MySQL.update.await('UPDATE dr_properties SET owner_citizenid = ?, for_sale = 0, sale_price = 0 WHERE id = ?', { buyerCid, propertyId })

    -- Registrar transacción
    MySQL.insert.await(
        'INSERT INTO dr_property_transactions (property_id, buyer_citizenid, seller_citizenid, type, amount) VALUES (?, ?, ?, ?, ?)',
        { propertyId, buyerCid, prop.owner_citizenid, 'sale', prop.sale_price }
    )

    LoadProperties()

    return { success = true, message = 'Propiedad comprada exitosamente por $' .. prop.sale_price }
end)

-- ============================================================
-- Callback: Obtener propiedades en venta/alquiler (mercado)
-- ============================================================
lib.callback.register('dr-realestate:server:getMarketListings', function(source)
    local sales = MySQL.query.await(
        'SELECT p.*, z.zone_name FROM dr_properties p JOIN dr_construction_zones z ON p.zone = z.id WHERE p.for_sale = 1 ORDER BY p.sale_price ASC'
    )
    local rentals = MySQL.query.await(
        'SELECT p.*, z.zone_name FROM dr_properties p JOIN dr_construction_zones z ON p.zone = z.id WHERE p.for_rent = 1 AND p.tenant_citizenid IS NULL ORDER BY p.rent_price ASC'
    )
    return { sales = sales or {}, rentals = rentals or {} }
end)

-- ============================================================
-- Callback: Obtener zonas disponibles
-- ============================================================
lib.callback.register('dr-realestate:server:getAvailableZones', function(source)
    local zones = MySQL.query.await('SELECT * FROM dr_construction_zones WHERE current_properties < max_properties')
    return zones or {}
end)

-- ============================================================
-- Deterioro de condición (cada hora real)
-- ============================================================
CreateThread(function()
    while true do
        Wait(1000 * 60 * 60) -- 1 hora
        local decayPerHour = Config.MarketConfig.conditionDecayPerDay / 24
        MySQL.update.await(
            'UPDATE dr_properties SET `condition` = GREATEST(`condition` - ?, 0) WHERE is_complete = 1',
            { decayPerHour }
        )
        -- Actualizar valores de mercado
        local props = MySQL.query.await('SELECT id, property_type, zone, `condition` FROM dr_properties WHERE is_complete = 1')
        if props then
            for _, p in ipairs(props) do
                local newValue = CalculateMarketValue(p.property_type, p.zone, p.condition)
                MySQL.update.await('UPDATE dr_properties SET market_value = ? WHERE id = ?', { newValue, p.id })
            end
        end
        LoadProperties()
        print('^3[dr-realestate]^0 Deterioro de condición aplicado y valores de mercado actualizados.')
    end
end)
