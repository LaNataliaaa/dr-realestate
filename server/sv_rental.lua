local QBCore = exports['qb-core']:GetCoreObject()

-- ============================================================
-- Utilidades
-- ============================================================
local function GetPlayerCitizenId(src)
    local Player = QBCore.Functions.GetPlayer(src)
    return Player and Player.PlayerData.citizenid or nil
end

-- ============================================================
-- Callback: Alquilar una propiedad
-- ============================================================
lib.callback.register('dr-realestate:server:rentProperty', function(source, propertyId)
    local src = source
    local citizenid = GetPlayerCitizenId(src)
    if not citizenid then return { success = false, message = 'Error de identificación.' } end

    local prop = MySQL.single.await(
        'SELECT * FROM dr_properties WHERE id = ? AND for_rent = 1 AND tenant_citizenid IS NULL',
        { propertyId }
    )
    if not prop then return { success = false, message = 'Propiedad no disponible para alquiler.' } end
    if prop.owner_citizenid == citizenid then return { success = false, message = 'No puedes alquilar tu propia propiedad.' } end

    local Player = QBCore.Functions.GetPlayer(src)
    -- Cobrar primer mes de alquiler
    if Player.PlayerData.money.bank < prop.rent_price then
        return { success = false, message = 'No tienes suficiente dinero. Necesitas $' .. prop.rent_price }
    end

    Player.Functions.RemoveMoney('bank', prop.rent_price, 'alquiler-propiedad-inmobiliaria')

    -- Pagar al dueño
    local Owner = QBCore.Functions.GetPlayerByCitizenId(prop.owner_citizenid)
    local ownerPayout = math.floor(prop.rent_price * (1 - Config.MarketConfig.taxRate))
    if Owner then
        Owner.Functions.AddMoney('bank', ownerPayout, 'cobro-alquiler-inmobiliaria')
        TriggerClientEvent('ox_lib:notify', Owner.PlayerData.source, {
            title = 'Inmobiliaria',
            description = 'Nuevo inquilino en "' .. prop.name .. '". Cobro: $' .. ownerPayout,
            type = 'success',
        })
    end

    -- Asignar inquilino
    MySQL.update.await('UPDATE dr_properties SET tenant_citizenid = ? WHERE id = ?', { citizenid, propertyId })

    -- Registrar pago
    MySQL.insert.await(
        'INSERT INTO dr_rental_payments (property_id, tenant_citizenid, amount) VALUES (?, ?, ?)',
        { propertyId, citizenid, prop.rent_price }
    )

    -- Registrar transacción
    MySQL.insert.await(
        'INSERT INTO dr_property_transactions (property_id, buyer_citizenid, seller_citizenid, type, amount) VALUES (?, ?, ?, ?, ?)',
        { propertyId, citizenid, prop.owner_citizenid, 'rent', prop.rent_price }
    )

    return { success = true, message = 'Propiedad alquilada exitosamente por $' .. prop.rent_price .. '/hora.' }
end)

-- ============================================================
-- Callback: Pagar alquiler manualmente
-- ============================================================
lib.callback.register('dr-realestate:server:payRent', function(source, propertyId)
    local src = source
    local citizenid = GetPlayerCitizenId(src)
    if not citizenid then return { success = false, message = 'Error de identificación.' } end

    local prop = MySQL.single.await(
        'SELECT * FROM dr_properties WHERE id = ? AND tenant_citizenid = ?',
        { propertyId, citizenid }
    )
    if not prop then return { success = false, message = 'No eres inquilino de esta propiedad.' } end

    local Player = QBCore.Functions.GetPlayer(src)
    if Player.PlayerData.money.bank < prop.rent_price then
        return { success = false, message = 'No tienes suficiente dinero. Necesitas $' .. prop.rent_price }
    end

    Player.Functions.RemoveMoney('bank', prop.rent_price, 'pago-alquiler-inmobiliaria')

    local ownerPayout = math.floor(prop.rent_price * (1 - Config.MarketConfig.taxRate))
    local Owner = QBCore.Functions.GetPlayerByCitizenId(prop.owner_citizenid)
    if Owner then
        Owner.Functions.AddMoney('bank', ownerPayout, 'cobro-alquiler-inmobiliaria')
    end

    MySQL.insert.await(
        'INSERT INTO dr_rental_payments (property_id, tenant_citizenid, amount) VALUES (?, ?, ?)',
        { propertyId, citizenid, prop.rent_price }
    )

    return { success = true, message = 'Alquiler pagado: $' .. prop.rent_price }
end)

-- ============================================================
-- Callback: Desalojar inquilino
-- ============================================================
lib.callback.register('dr-realestate:server:evictTenant', function(source, propertyId)
    local citizenid = GetPlayerCitizenId(source)
    if not citizenid then return { success = false, message = 'Error de identificación.' } end

    local prop = MySQL.single.await(
        'SELECT * FROM dr_properties WHERE id = ? AND owner_citizenid = ?',
        { propertyId, citizenid }
    )
    if not prop then return { success = false, message = 'No eres el dueño de esta propiedad.' } end
    if not prop.tenant_citizenid or prop.tenant_citizenid == '' then
        return { success = false, message = 'Esta propiedad no tiene inquilino.' }
    end

    local tenantCid = prop.tenant_citizenid

    MySQL.update.await('UPDATE dr_properties SET tenant_citizenid = NULL WHERE id = ?', { propertyId })

    -- Notificar al inquilino si está online
    local Tenant = QBCore.Functions.GetPlayerByCitizenId(tenantCid)
    if Tenant then
        TriggerClientEvent('ox_lib:notify', Tenant.PlayerData.source, {
            title = 'Inmobiliaria',
            description = 'Has sido desalojado de "' .. prop.name .. '".',
            type = 'error',
        })
    end

    return { success = true, message = 'Inquilino desalojado de "' .. prop.name .. '".' }
end)

-- ============================================================
-- Callback: Cobrar alquileres (dueño manual)
-- ============================================================
lib.callback.register('dr-realestate:server:collectRent', function(source, propertyId)
    local citizenid = GetPlayerCitizenId(source)
    if not citizenid then return { success = false, message = 'Error de identificación.' } end

    local prop = MySQL.single.await(
        'SELECT * FROM dr_properties WHERE id = ? AND owner_citizenid = ?',
        { propertyId, citizenid }
    )
    if not prop then return { success = false, message = 'No eres el dueño de esta propiedad.' } end
    if not prop.tenant_citizenid or prop.tenant_citizenid == '' then
        return { success = false, message = 'No hay inquilino en esta propiedad.' }
    end

    -- Verificar pagos pendientes
    local lastPayment = MySQL.single.await(
        'SELECT paid_at FROM dr_rental_payments WHERE property_id = ? AND tenant_citizenid = ? ORDER BY paid_at DESC LIMIT 1',
        { propertyId, prop.tenant_citizenid }
    )

    if lastPayment then
        return { success = true, message = 'Último pago registrado: ' .. tostring(lastPayment.paid_at) .. '. El cobro automático se realiza cada hora.' }
    else
        return { success = true, message = 'No hay pagos registrados aún.' }
    end
end)

-- ============================================================
-- Thread: Cobro automático de alquileres cada hora
-- ============================================================
CreateThread(function()
    while true do
        Wait(1000 * 60 * Config.MarketConfig.rentCollectionIntervalMinutes)

        local rentedProps = MySQL.query.await(
            'SELECT * FROM dr_properties WHERE for_rent = 1 AND tenant_citizenid IS NOT NULL'
        )
        if rentedProps then
            for _, prop in ipairs(rentedProps) do
                local Tenant = QBCore.Functions.GetPlayerByCitizenId(prop.tenant_citizenid)
                local paid = false

                if Tenant then
                    if Tenant.PlayerData.money.bank >= prop.rent_price then
                        Tenant.Functions.RemoveMoney('bank', prop.rent_price, 'alquiler-automatico')
                        paid = true
                        TriggerClientEvent('ox_lib:notify', Tenant.PlayerData.source, {
                            title = 'Alquiler',
                            description = 'Pago automático de $' .. prop.rent_price .. ' por "' .. prop.name .. '".',
                            type = 'inform',
                        })
                    else
                        TriggerClientEvent('ox_lib:notify', Tenant.PlayerData.source, {
                            title = 'Alquiler',
                            description = '¡No pudiste pagar el alquiler de "' .. prop.name .. '"!',
                            type = 'error',
                        })
                    end
                end

                if paid then
                    local ownerPayout = math.floor(prop.rent_price * (1 - Config.MarketConfig.taxRate))
                    local Owner = QBCore.Functions.GetPlayerByCitizenId(prop.owner_citizenid)
                    if Owner then
                        Owner.Functions.AddMoney('bank', ownerPayout, 'cobro-alquiler-automatico')
                    end

                    MySQL.insert.await(
                        'INSERT INTO dr_rental_payments (property_id, tenant_citizenid, amount) VALUES (?, ?, ?)',
                        { prop.id, prop.tenant_citizenid, prop.rent_price }
                    )
                else
                    -- Contar pagos perdidos
                    local missedCount = MySQL.scalar.await([[
                        SELECT TIMESTAMPDIFF(HOUR,
                            COALESCE(
                                (SELECT MAX(paid_at) FROM dr_rental_payments WHERE property_id = ? AND tenant_citizenid = ?),
                                (SELECT created_at FROM dr_properties WHERE id = ?)
                            ),
                            NOW()
                        )
                    ]], { prop.id, prop.tenant_citizenid, prop.id })

                    if missedCount and missedCount >= Config.MarketConfig.missedPaymentsToEvict then
                        MySQL.update.await('UPDATE dr_properties SET tenant_citizenid = NULL WHERE id = ?', { prop.id })

                        if Tenant then
                            TriggerClientEvent('ox_lib:notify', Tenant.PlayerData.source, {
                                title = 'Desalojo',
                                description = 'Has sido desalojado de "' .. prop.name .. '" por impago.',
                                type = 'error',
                            })
                        end

                        local Owner = QBCore.Functions.GetPlayerByCitizenId(prop.owner_citizenid)
                        if Owner then
                            TriggerClientEvent('ox_lib:notify', Owner.PlayerData.source, {
                                title = 'Inmobiliaria',
                                description = 'Inquilino desalojado de "' .. prop.name .. '" por impago.',
                                type = 'inform',
                            })
                        end

                        print('^3[dr-realestate]^0 Inquilino desalojado de propiedad #' .. prop.id .. ' por impago.')
                    end
                end
            end
        end
    end
end)
