local QBCore = exports['qb-core']:GetCoreObject()

-- ============================================================
-- Utilidades
-- ============================================================
local function GetPlayerCitizenId(src)
    local Player = QBCore.Functions.GetPlayer(src)
    return Player and Player.PlayerData.citizenid or nil
end

-- ============================================================
-- Callback: Estadísticas de zona
-- ============================================================
lib.callback.register('dr-realestate:server:getZoneStats', function(source)
    local zones = MySQL.query.await('SELECT * FROM dr_construction_zones')
    local stats = {}

    if zones then
        for _, zone in ipairs(zones) do
            local avgPrice = MySQL.scalar.await(
                'SELECT COALESCE(AVG(market_value), 0) FROM dr_properties WHERE zone = ? AND is_complete = 1',
                { zone.id }
            )
            local totalSales = MySQL.scalar.await(
                'SELECT COUNT(*) FROM dr_property_transactions WHERE property_id IN (SELECT id FROM dr_properties WHERE zone = ?) AND type = ?',
                { zone.id, 'sale' }
            )
            local availablePlots = zone.max_properties - zone.current_properties
            local totalProperties = MySQL.scalar.await(
                'SELECT COUNT(*) FROM dr_properties WHERE zone = ?',
                { zone.id }
            )

            stats[#stats + 1] = {
                id = zone.id,
                name = zone.zone_name,
                type = zone.zone_type,
                avgPrice = math.floor(avgPrice or 0),
                totalSales = totalSales or 0,
                availablePlots = availablePlots,
                maxProperties = zone.max_properties,
                currentProperties = totalProperties or 0,
                landValueMultiplier = zone.land_value_multiplier,
                demandMultiplier = zone.demand_multiplier,
            }
        end
    end

    return stats
end)

-- ============================================================
-- Callback: Renovar propiedad (restaurar condición)
-- ============================================================
lib.callback.register('dr-realestate:server:renovateProperty', function(source, propertyId)
    local src = source
    local citizenid = GetPlayerCitizenId(src)
    if not citizenid then return { success = false, message = 'Error de identificación.' } end

    local prop = MySQL.single.await(
        'SELECT * FROM dr_properties WHERE id = ? AND owner_citizenid = ? AND is_complete = 1',
        { propertyId, citizenid }
    )
    if not prop then return { success = false, message = 'Propiedad no encontrada, no terminada, o no eres el dueño.' } end

    if prop.condition >= 95 then
        return { success = false, message = 'La propiedad está en buen estado, no necesita renovación.' }
    end

    local typeData = Config.PropertyTypes[prop.property_type]
    if not typeData then return { success = false, message = 'Error de configuración.' } end

    local conditionLoss = 100 - prop.condition
    local renovationCost = math.floor(typeData.basePrice * Config.MarketConfig.renovationCostMultiplier * (conditionLoss / 100))

    local Player = QBCore.Functions.GetPlayer(src)
    if Player.PlayerData.money.bank < renovationCost then
        return { success = false, message = 'No tienes suficiente dinero. Coste de renovación: $' .. renovationCost }
    end

    Player.Functions.RemoveMoney('bank', renovationCost, 'renovacion-propiedad')

    MySQL.update.await('UPDATE dr_properties SET `condition` = 100 WHERE id = ?', { propertyId })

    -- Recalcular valor de mercado
    local newValue = math.floor(typeData.basePrice * (prop.land_value_multiplier or 1.0) * (prop.demand_multiplier or 1.0))
    MySQL.update.await('UPDATE dr_properties SET market_value = ? WHERE id = ?', { newValue, propertyId })

    return {
        success = true,
        message = 'Propiedad renovada por $' .. renovationCost .. '. Condición restaurada al 100%.',
        cost = renovationCost,
    }
end)

-- ============================================================
-- Callback: Datos para el dashboard NUI
-- ============================================================
lib.callback.register('dr-realestate:server:getDashboardData', function(source)
    local citizenid = GetPlayerCitizenId(source)

    -- Estadísticas de zona
    local zones = MySQL.query.await('SELECT * FROM dr_construction_zones')
    local zoneStats = {}
    if zones then
        for _, zone in ipairs(zones) do
            local avgPrice = MySQL.scalar.await(
                'SELECT COALESCE(AVG(market_value), 0) FROM dr_properties WHERE zone = ? AND is_complete = 1',
                { zone.id }
            )
            zoneStats[#zoneStats + 1] = {
                name = zone.zone_name,
                type = zone.zone_type,
                avgPrice = math.floor(avgPrice or 0),
                available = zone.max_properties - zone.current_properties,
                total = zone.max_properties,
                demand = zone.demand_multiplier,
            }
        end
    end

    -- Propiedades del jugador
    local myProps = {}
    local totalValue = 0
    local totalRentalIncome = 0
    if citizenid then
        local props = MySQL.query.await(
            'SELECT p.*, z.zone_name FROM dr_properties p JOIN dr_construction_zones z ON p.zone = z.id WHERE p.owner_citizenid = ?',
            { citizenid }
        )
        if props then
            for _, p in ipairs(props) do
                totalValue = totalValue + (p.market_value or 0)
                if p.tenant_citizenid and p.tenant_citizenid ~= '' then
                    totalRentalIncome = totalRentalIncome + (p.rent_price or 0)
                end
                myProps[#myProps + 1] = {
                    id = p.id,
                    name = p.name,
                    type = p.property_type,
                    condition = p.condition,
                    isComplete = p.is_complete == 1,
                    marketValue = p.market_value,
                    forSale = p.for_sale == 1,
                    forRent = p.for_rent == 1,
                    hasTenant = p.tenant_citizenid ~= nil and p.tenant_citizenid ~= '',
                    progress = p.construction_progress,
                    zoneName = p.zone_name,
                }
            end
        end
    end

    -- Transacciones recientes
    local recentTx = MySQL.query.await(
        'SELECT t.*, p.name as property_name FROM dr_property_transactions t JOIN dr_properties p ON t.property_id = p.id ORDER BY t.created_at DESC LIMIT 10'
    )

    return {
        zoneStats = zoneStats,
        myProperties = myProps,
        totalValue = totalValue,
        totalRentalIncome = totalRentalIncome,
        recentTransactions = recentTx or {},
    }
end)

-- ============================================================
-- Thread: Registro periódico del historial de mercado
-- ============================================================
CreateThread(function()
    while true do
        Wait(1000 * 60 * Config.MarketConfig.updateIntervalMinutes)

        local zones = MySQL.query.await('SELECT * FROM dr_construction_zones')
        if zones then
            for _, zone in ipairs(zones) do
                local avgPrice = MySQL.scalar.await(
                    'SELECT COALESCE(AVG(market_value), 0) FROM dr_properties WHERE zone = ? AND is_complete = 1',
                    { zone.id }
                )
                local totalSales = MySQL.scalar.await(
                    'SELECT COUNT(*) FROM dr_property_transactions WHERE property_id IN (SELECT id FROM dr_properties WHERE zone = ?) AND type = ?',
                    { zone.id, 'sale' }
                )

                MySQL.insert.await(
                    'INSERT INTO dr_property_market_history (zone, avg_price, total_sales) VALUES (?, ?, ?)',
                    { zone.id, math.floor(avgPrice or 0), totalSales or 0 }
                )

                -- Ajustar demanda basada en actividad reciente
                local recentSales = MySQL.scalar.await([[
                    SELECT COUNT(*) FROM dr_property_transactions
                    WHERE property_id IN (SELECT id FROM dr_properties WHERE zone = ?)
                    AND type = 'sale'
                    AND created_at > DATE_SUB(NOW(), INTERVAL 24 HOUR)
                ]], { zone.id })

                local newDemand = zone.demand_multiplier
                if recentSales and recentSales > 3 then
                    newDemand = math.min(newDemand + 0.1, 3.0)
                elseif recentSales and recentSales == 0 then
                    newDemand = math.max(newDemand - 0.05, 0.3)
                end

                if newDemand ~= zone.demand_multiplier then
                    MySQL.update.await(
                        'UPDATE dr_construction_zones SET demand_multiplier = ? WHERE id = ?',
                        { newDemand, zone.id }
                    )
                end
            end
        end

        print('^3[dr-realestate]^0 Historial de mercado actualizado y demanda ajustada.')
    end
end)
