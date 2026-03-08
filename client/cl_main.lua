local QBCore = exports['qb-core']:GetCoreObject()
local DashboardOpen = false

-- ============================================================
-- Blips
-- ============================================================
local function CreateOfficeBlip()
    local cfg = Config.ConstructionOffice
    local blip = AddBlipForCoord(cfg.coords.x, cfg.coords.y, cfg.coords.z)
    SetBlipSprite(blip, cfg.blip.sprite)
    SetBlipDisplay(blip, 4)
    SetBlipScale(blip, cfg.blip.scale)
    SetBlipColour(blip, cfg.blip.color)
    SetBlipAsShortRange(blip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(cfg.blip.label)
    EndTextCommandSetBlipName(blip)
end

CreateThread(function()
    CreateOfficeBlip()
end)

-- ============================================================
-- qb-target: Oficina de Inmobiliaria
-- ============================================================
CreateThread(function()
    local cfg = Config.ConstructionOffice
    exports['qb-target']:AddBoxZone('dr_realestate_office', vector3(cfg.coords.x, cfg.coords.y, cfg.coords.z), 2.5, 2.5, {
        name = 'dr_realestate_office',
        heading = cfg.coords.w,
        debugPoly = false,
        minZ = cfg.coords.z - 1.0,
        maxZ = cfg.coords.z + 2.0,
    }, {
        options = {
            {
                type = 'client',
                event = 'dr-realestate:client:openMainMenu',
                icon = 'fas fa-building',
                label = 'Oficina de Inmobiliaria',
            },
        },
        distance = 2.5,
    })
end)

-- ============================================================
-- Menú Principal
-- ============================================================
RegisterNetEvent('dr-realestate:client:openMainMenu', function()
    lib.registerContext({
        id = 'dr_realestate_main',
        title = '🏗️ Inmobiliaria DiversidadRP',
        options = {
            {
                title = '🏞️ Comprar Terreno',
                description = 'Adquiere una parcela en una zona disponible',
                icon = 'map-location-dot',
                event = 'dr-realestate:client:buyLandMenu',
            },
            {
                title = '🏠 Mis Propiedades',
                description = 'Gestiona tus propiedades existentes',
                icon = 'house-user',
                event = 'dr-realestate:client:myPropertiesMenu',
            },
            {
                title = '📊 Mercado Inmobiliario',
                description = 'Compra o alquila propiedades disponibles',
                icon = 'store',
                event = 'dr-realestate:client:marketMenu',
            },
            {
                title = '🔨 Mis Obras',
                description = 'Revisa el estado de tus construcciones',
                icon = 'helmet-safety',
                event = 'dr-realestate:client:myConstructionsMenu',
            },
            {
                title = '📈 Panel de Mercado',
                description = 'Vista general del mercado inmobiliario',
                icon = 'chart-line',
                event = 'dr-realestate:client:openDashboard',
            },
        },
    })
    lib.showContext('dr_realestate_main')
end)

-- ============================================================
-- Menú: Comprar Terreno
-- ============================================================
RegisterNetEvent('dr-realestate:client:buyLandMenu', function()
    local zones = lib.callback.await('dr-realestate:server:getAvailableZones', false)
    if not zones or #zones == 0 then
        lib.notify({ title = 'Inmobiliaria', description = 'No hay zonas disponibles.', type = 'error' })
        return
    end

    local options = {}
    for _, zone in ipairs(zones) do
        local available = zone.max_properties - zone.current_properties
        local typeLabel = zone.zone_type == 'residential' and 'Residencial' or (zone.zone_type == 'commercial' and 'Comercial' or 'Industrial')
        options[#options + 1] = {
            title = '📍 ' .. zone.zone_name,
            description = typeLabel .. ' | Parcelas: ' .. available .. '/' .. zone.max_properties .. ' | Valor terreno: x' .. zone.land_value_multiplier,
            icon = 'location-dot',
            event = 'dr-realestate:client:selectPropertyType',
            args = { zoneId = zone.id, zoneName = zone.zone_name },
        }
    end

    lib.registerContext({
        id = 'dr_realestate_zones',
        title = '🏞️ Zonas Disponibles',
        menu = 'dr_realestate_main',
        options = options,
    })
    lib.showContext('dr_realestate_zones')
end)

-- ============================================================
-- Menú: Seleccionar tipo de propiedad
-- ============================================================
RegisterNetEvent('dr-realestate:client:selectPropertyType', function(data)
    local options = {}
    for key, pType in pairs(Config.PropertyTypes) do
        local landPrice = math.floor(pType.basePrice * 0.3)
        options[#options + 1] = {
            title = pType.label,
            description = 'Precio terreno: ~$' .. landPrice .. ' | Fases: ' .. #pType.constructionPhases,
            icon = pType.icon,
            event = 'dr-realestate:client:confirmPurchase',
            args = { zoneId = data.zoneId, zoneName = data.zoneName, propertyType = key, label = pType.label },
        }
    end

    lib.registerContext({
        id = 'dr_realestate_property_types',
        title = '🏗️ Tipo de Propiedad - ' .. data.zoneName,
        menu = 'dr_realestate_zones',
        options = options,
    })
    lib.showContext('dr_realestate_property_types')
end)

-- ============================================================
-- Confirmar compra de terreno
-- ============================================================
RegisterNetEvent('dr-realestate:client:confirmPurchase', function(data)
    local confirm = lib.alertDialog({
        header = 'Confirmar Compra',
        content = '¿Deseas comprar un terreno para **' .. data.label .. '** en **' .. data.zoneName .. '**?\n\nSe cobrará el precio del terreno + impuestos de tu cuenta bancaria.',
        centered = true,
        cancel = true,
        labels = { confirm = 'Comprar', cancel = 'Cancelar' },
    })

    if confirm == 'confirm' then
        local result = lib.callback.await('dr-realestate:server:purchaseLand', false, data.zoneId, data.propertyType)
        if result.success then
            lib.notify({ title = 'Inmobiliaria', description = result.message, type = 'success' })
        else
            lib.notify({ title = 'Inmobiliaria', description = result.message, type = 'error' })
        end
    end
end)

-- ============================================================
-- Menú: Mis Propiedades
-- ============================================================
RegisterNetEvent('dr-realestate:client:myPropertiesMenu', function()
    local props = lib.callback.await('dr-realestate:server:getMyProperties', false)
    if not props or #props == 0 then
        lib.notify({ title = 'Inmobiliaria', description = 'No tienes propiedades.', type = 'inform' })
        return
    end

    local options = {}
    for _, p in ipairs(props) do
        local typeData = Config.PropertyTypes[p.property_type] or {}
        local status = p.is_complete == 1 and '✅ Terminada' or ('🔨 En obra: ' .. p.construction_progress .. '%')
        local tenantInfo = ''
        if p.tenant_citizenid and p.tenant_citizenid ~= '' then
            tenantInfo = ' | 👤 Alquilada'
        end
        options[#options + 1] = {
            title = (typeData.label or p.property_type) .. ' - ' .. (p.zone_name or 'Desconocida'),
            description = status .. ' | Condición: ' .. p.condition .. '% | Valor: $' .. (p.market_value or 0) .. tenantInfo,
            icon = typeData.icon or 'house',
            event = 'dr-realestate:client:propertyManageMenu',
            args = { propertyId = p.id, propertyName = p.name, isComplete = p.is_complete == 1, forSale = p.for_sale == 1, forRent = p.for_rent == 1, hasTenant = (p.tenant_citizenid ~= nil and p.tenant_citizenid ~= ''), condition = p.condition },
        }
    end

    lib.registerContext({
        id = 'dr_realestate_my_properties',
        title = '🏠 Mis Propiedades (' .. #props .. ')',
        menu = 'dr_realestate_main',
        options = options,
    })
    lib.showContext('dr_realestate_my_properties')
end)

-- ============================================================
-- Menú: Gestionar propiedad individual
-- ============================================================
RegisterNetEvent('dr-realestate:client:propertyManageMenu', function(data)
    local options = {}

    if data.isComplete then
        if not data.forSale and not data.forRent then
            options[#options + 1] = {
                title = '💰 Poner en Venta',
                description = 'Lista la propiedad en el mercado de ventas',
                icon = 'tag',
                event = 'dr-realestate:client:setForSale',
                args = { propertyId = data.propertyId },
            }
            options[#options + 1] = {
                title = '🔑 Poner en Alquiler',
                description = 'Lista la propiedad para alquiler',
                icon = 'key',
                event = 'dr-realestate:client:setForRent',
                args = { propertyId = data.propertyId },
            }
        else
            options[#options + 1] = {
                title = '❌ Retirar del Mercado',
                description = 'Quitar la propiedad de venta/alquiler',
                icon = 'ban',
                event = 'dr-realestate:client:removeFromMarket',
                args = { propertyId = data.propertyId },
            }
        end

        if data.hasTenant then
            options[#options + 1] = {
                title = '🚪 Desalojar Inquilino',
                description = 'Expulsar al inquilino actual',
                icon = 'person-walking-arrow-right',
                event = 'dr-realestate:client:evictTenant',
                args = { propertyId = data.propertyId },
            }
            options[#options + 1] = {
                title = '💵 Info Alquiler',
                description = 'Ver estado de pagos de alquiler',
                icon = 'money-bill-wave',
                event = 'dr-realestate:client:collectRent',
                args = { propertyId = data.propertyId },
            }
        end

        if data.condition < 95 then
            options[#options + 1] = {
                title = '🔧 Renovar Propiedad',
                description = 'Restaurar la condición al 100%',
                icon = 'screwdriver-wrench',
                event = 'dr-realestate:client:renovateProperty',
                args = { propertyId = data.propertyId },
            }
        end
    end

    options[#options + 1] = {
        title = '📋 Ver Detalles',
        description = 'Información detallada de la propiedad',
        icon = 'circle-info',
        event = 'dr-realestate:client:viewPropertyDetails',
        args = { propertyId = data.propertyId },
    }

    lib.registerContext({
        id = 'dr_realestate_manage_property',
        title = '⚙️ ' .. (data.propertyName or 'Propiedad'),
        menu = 'dr_realestate_my_properties',
        options = options,
    })
    lib.showContext('dr_realestate_manage_property')
end)

-- ============================================================
-- Poner en venta
-- ============================================================
RegisterNetEvent('dr-realestate:client:setForSale', function(data)
    local input = lib.inputDialog('Poner en Venta', {
        { type = 'number', label = 'Precio de Venta ($)', icon = 'dollar-sign', required = true, min = 1000 },
    })
    if not input then return end

    local result = lib.callback.await('dr-realestate:server:listForSale', false, data.propertyId, input[1])
    lib.notify({ title = 'Inmobiliaria', description = result.message, type = result.success and 'success' or 'error' })
end)

-- ============================================================
-- Poner en alquiler
-- ============================================================
RegisterNetEvent('dr-realestate:client:setForRent', function(data)
    local input = lib.inputDialog('Poner en Alquiler', {
        { type = 'number', label = 'Precio de Alquiler ($/hora)', icon = 'dollar-sign', required = true, min = 100 },
    })
    if not input then return end

    local result = lib.callback.await('dr-realestate:server:listForRent', false, data.propertyId, input[1])
    lib.notify({ title = 'Inmobiliaria', description = result.message, type = result.success and 'success' or 'error' })
end)

-- ============================================================
-- Retirar del mercado
-- ============================================================
RegisterNetEvent('dr-realestate:client:removeFromMarket', function(data)
    local result = lib.callback.await('dr-realestate:server:removeFromMarket', false, data.propertyId)
    lib.notify({ title = 'Inmobiliaria', description = result.message, type = result.success and 'success' or 'error' })
end)

-- ============================================================
-- Desalojar inquilino
-- ============================================================
RegisterNetEvent('dr-realestate:client:evictTenant', function(data)
    local confirm = lib.alertDialog({
        header = 'Confirmar Desalojo',
        content = '¿Estás seguro de que deseas desalojar al inquilino?',
        centered = true,
        cancel = true,
        labels = { confirm = 'Desalojar', cancel = 'Cancelar' },
    })
    if confirm == 'confirm' then
        local result = lib.callback.await('dr-realestate:server:evictTenant', false, data.propertyId)
        lib.notify({ title = 'Inmobiliaria', description = result.message, type = result.success and 'success' or 'error' })
    end
end)

-- ============================================================
-- Cobrar alquiler (info)
-- ============================================================
RegisterNetEvent('dr-realestate:client:collectRent', function(data)
    local result = lib.callback.await('dr-realestate:server:collectRent', false, data.propertyId)
    lib.notify({ title = 'Alquiler', description = result.message, type = 'inform' })
end)

-- ============================================================
-- Renovar propiedad
-- ============================================================
RegisterNetEvent('dr-realestate:client:renovateProperty', function(data)
    local confirm = lib.alertDialog({
        header = 'Renovar Propiedad',
        content = '¿Deseas renovar la propiedad? El coste se calculará según el deterioro actual.',
        centered = true,
        cancel = true,
        labels = { confirm = 'Renovar', cancel = 'Cancelar' },
    })
    if confirm == 'confirm' then
        local result = lib.callback.await('dr-realestate:server:renovateProperty', false, data.propertyId)
        lib.notify({ title = 'Inmobiliaria', description = result.message, type = result.success and 'success' or 'error' })
    end
end)

-- ============================================================
-- Ver detalles
-- ============================================================
RegisterNetEvent('dr-realestate:client:viewPropertyDetails', function(data)
    local prop = lib.callback.await('dr-realestate:server:getPropertyDetails', false, data.propertyId)
    if not prop then
        lib.notify({ title = 'Inmobiliaria', description = 'No se pudieron cargar los detalles.', type = 'error' })
        return
    end

    local typeData = Config.PropertyTypes[prop.property_type] or {}
    local phaseData = Config.ConstructionPhases[prop.construction_phase] or {}

    local details = '**' .. prop.name .. '**\n\n'
    details = details .. '📍 Zona: ' .. (prop.zone_name or 'Desconocida') .. '\n'
    details = details .. '🏗️ Tipo: ' .. (typeData.label or prop.property_type) .. '\n'
    details = details .. '💰 Valor de mercado: $' .. (prop.market_value or 0) .. '\n'
    details = details .. '🔧 Condición: ' .. prop.condition .. '%\n'

    if prop.is_complete == 0 then
        details = details .. '\n**Construcción:**\n'
        details = details .. '📊 Progreso: ' .. prop.construction_progress .. '%\n'
        details = details .. '🔨 Fase: ' .. (phaseData.label or prop.construction_phase) .. '\n'

        if prop.materials and #prop.materials > 0 then
            details = details .. '\n**Materiales necesarios:**\n'
            for _, mat in ipairs(prop.materials) do
                local matData = Config.Materials[mat.material_name] or {}
                local icon = mat.delivered_qty >= mat.required_qty and '✅' or '⬜'
                details = details .. icon .. ' ' .. (matData.label or mat.material_name) .. ': ' .. mat.delivered_qty .. '/' .. mat.required_qty .. '\n'
            end
        end
    end

    if prop.for_sale == 1 then
        details = details .. '\n💰 En venta por: $' .. prop.sale_price .. '\n'
    end
    if prop.for_rent == 1 then
        details = details .. '\n🔑 En alquiler por: $' .. prop.rent_price .. '/hora\n'
    end
    if prop.tenant_citizenid and prop.tenant_citizenid ~= '' then
        details = details .. '\n👤 Inquilino: Sí\n'
    end

    lib.alertDialog({
        header = 'Detalles de Propiedad',
        content = details,
        centered = true,
        cancel = false,
    })
end)

-- ============================================================
-- Menú: Mercado Inmobiliario
-- ============================================================
RegisterNetEvent('dr-realestate:client:marketMenu', function()
    local listings = lib.callback.await('dr-realestate:server:getMarketListings', false)

    local options = {}

    if listings.sales and #listings.sales > 0 then
        for _, p in ipairs(listings.sales) do
            local typeData = Config.PropertyTypes[p.property_type] or {}
            options[#options + 1] = {
                title = '💰 ' .. (typeData.label or p.property_type) .. ' - ' .. (p.zone_name or ''),
                description = 'Venta: $' .. p.sale_price .. ' | Condición: ' .. p.condition .. '%',
                icon = typeData.icon or 'house',
                event = 'dr-realestate:client:buyProperty',
                args = { propertyId = p.id, name = p.name, price = p.sale_price },
            }
        end
    end

    if listings.rentals and #listings.rentals > 0 then
        for _, p in ipairs(listings.rentals) do
            local typeData = Config.PropertyTypes[p.property_type] or {}
            options[#options + 1] = {
                title = '🔑 ' .. (typeData.label or p.property_type) .. ' - ' .. (p.zone_name or ''),
                description = 'Alquiler: $' .. p.rent_price .. '/hora | Condición: ' .. p.condition .. '%',
                icon = typeData.icon or 'key',
                event = 'dr-realestate:client:rentPropertyMenu',
                args = { propertyId = p.id, name = p.name, price = p.rent_price },
            }
        end
    end

    if #options == 0 then
        options[#options + 1] = {
            title = 'No hay propiedades disponibles',
            description = 'El mercado está vacío actualmente',
            icon = 'circle-xmark',
            disabled = true,
        }
    end

    lib.registerContext({
        id = 'dr_realestate_market',
        title = '📊 Mercado Inmobiliario',
        menu = 'dr_realestate_main',
        options = options,
    })
    lib.showContext('dr_realestate_market')
end)

-- ============================================================
-- Comprar propiedad del mercado
-- ============================================================
RegisterNetEvent('dr-realestate:client:buyProperty', function(data)
    local confirm = lib.alertDialog({
        header = 'Comprar Propiedad',
        content = '¿Deseas comprar **' .. data.name .. '** por **$' .. data.price .. '**?\n\nSe descontará de tu cuenta bancaria.',
        centered = true,
        cancel = true,
        labels = { confirm = 'Comprar', cancel = 'Cancelar' },
    })
    if confirm == 'confirm' then
        local result = lib.callback.await('dr-realestate:server:sellProperty', false, data.propertyId)
        lib.notify({ title = 'Inmobiliaria', description = result.message, type = result.success and 'success' or 'error' })
    end
end)

-- ============================================================
-- Alquilar propiedad del mercado
-- ============================================================
RegisterNetEvent('dr-realestate:client:rentPropertyMenu', function(data)
    local confirm = lib.alertDialog({
        header = 'Alquilar Propiedad',
        content = '¿Deseas alquilar **' .. data.name .. '** por **$' .. data.price .. '/hora**?\n\nSe cobrará el primer pago inmediatamente.',
        centered = true,
        cancel = true,
        labels = { confirm = 'Alquilar', cancel = 'Cancelar' },
    })
    if confirm == 'confirm' then
        local result = lib.callback.await('dr-realestate:server:rentProperty', false, data.propertyId)
        lib.notify({ title = 'Inmobiliaria', description = result.message, type = result.success and 'success' or 'error' })
    end
end)

-- ============================================================
-- Menú: Mis Obras (Construcciones en curso)
-- ============================================================
RegisterNetEvent('dr-realestate:client:myConstructionsMenu', function()
    local constructions = lib.callback.await('dr-realestate:server:getMyConstructions', false)
    if not constructions or #constructions == 0 then
        lib.notify({ title = 'Inmobiliaria', description = 'No tienes obras en curso.', type = 'inform' })
        return
    end

    local options = {}
    for _, c in ipairs(constructions) do
        local typeData = Config.PropertyTypes[c.property_type] or {}
        local phaseData = Config.ConstructionPhases[c.construction_phase] or {}
        options[#options + 1] = {
            title = '🔨 ' .. (typeData.label or c.property_type) .. ' - ' .. (c.zone_name or ''),
            description = 'Fase: ' .. (phaseData.label or c.construction_phase) .. ' | Progreso: ' .. c.construction_progress .. '%',
            icon = 'helmet-safety',
            event = 'dr-realestate:client:constructionManageMenu',
            args = { propertyId = c.id, propertyName = c.name },
            progress = c.construction_progress,
        }
    end

    lib.registerContext({
        id = 'dr_realestate_constructions',
        title = '🔨 Mis Obras (' .. #constructions .. ')',
        menu = 'dr_realestate_main',
        options = options,
    })
    lib.showContext('dr_realestate_constructions')
end)

-- ============================================================
-- Menú: Gestionar obra individual
-- ============================================================
RegisterNetEvent('dr-realestate:client:constructionManageMenu', function(data)
    local status = lib.callback.await('dr-realestate:server:getConstructionStatus', false, data.propertyId)
    if not status then
        lib.notify({ title = 'Inmobiliaria', description = 'No se pudo cargar el estado de la obra.', type = 'error' })
        return
    end

    local options = {}
    local phaseData = status.phaseInfo or {}

    -- Materiales necesarios
    if status.materials and #status.materials > 0 then
        for _, mat in ipairs(status.materials) do
            local matData = Config.Materials[mat.material_name] or {}
            local remaining = mat.required_qty - mat.delivered_qty
            local icon = remaining <= 0 and 'circle-check' or 'box-open'

            options[#options + 1] = {
                title = (matData.label or mat.material_name) .. ' (' .. mat.delivered_qty .. '/' .. mat.required_qty .. ')',
                description = remaining > 0 and ('Faltan ' .. remaining .. ' unidades - Click para entregar') or 'Completado ✅',
                icon = icon,
                disabled = remaining <= 0,
                event = remaining > 0 and 'dr-realestate:client:deliverMaterialMenu' or nil,
                args = remaining > 0 and { propertyId = data.propertyId, materialName = mat.material_name, materialLabel = matData.label or mat.material_name, remaining = remaining } or nil,
            }
        end
    end

    -- Botón de avanzar fase
    local allDelivered = true
    for _, mat in ipairs(status.materials or {}) do
        if mat.delivered_qty < mat.required_qty then
            allDelivered = false
            break
        end
    end

    options[#options + 1] = {
        title = '⏩ Avanzar Fase',
        description = allDelivered and 'Todos los materiales entregados - ¡Listo para avanzar!' or 'Entrega todos los materiales primero',
        icon = 'forward',
        disabled = not allDelivered,
        event = allDelivered and 'dr-realestate:client:advanceConstruction' or nil,
        args = allDelivered and { propertyId = data.propertyId } or nil,
    }

    local phaseLabel = phaseData.label or (status.property and status.property.construction_phase or 'Desconocida')
    lib.registerContext({
        id = 'dr_realestate_construction_manage',
        title = '🔨 ' .. phaseLabel .. ' (' .. (status.currentPhaseIndex or '?') .. '/' .. (status.totalPhases or '?') .. ')',
        menu = 'dr_realestate_constructions',
        options = options,
    })
    lib.showContext('dr_realestate_construction_manage')
end)

-- ============================================================
-- Entregar material
-- ============================================================
RegisterNetEvent('dr-realestate:client:deliverMaterialMenu', function(data)
    local input = lib.inputDialog('Entregar ' .. data.materialLabel, {
        { type = 'number', label = 'Cantidad a entregar (máx: ' .. data.remaining .. ')', icon = 'boxes-stacked', required = true, min = 1, max = data.remaining },
    })
    if not input then return end

    local result = lib.callback.await('dr-realestate:server:deliverMaterials', false, data.propertyId, data.materialName, input[1])
    lib.notify({ title = 'Construcción', description = result.message, type = result.success and 'success' or 'error' })

    if result.success then
        -- Reabrir el menú de gestión de obra
        TriggerEvent('dr-realestate:client:constructionManageMenu', { propertyId = data.propertyId })
    end
end)

-- ============================================================
-- Avanzar construcción
-- ============================================================
RegisterNetEvent('dr-realestate:client:advanceConstruction', function(data)
    local confirm = lib.alertDialog({
        header = 'Avanzar Fase de Construcción',
        content = '¿Deseas avanzar a la siguiente fase de construcción?',
        centered = true,
        cancel = true,
        labels = { confirm = 'Avanzar', cancel = 'Cancelar' },
    })
    if confirm == 'confirm' then
        local result = lib.callback.await('dr-realestate:server:advanceConstruction', false, data.propertyId)
        lib.notify({ title = 'Construcción', description = result.message, type = result.success and 'success' or 'error' })
    end
end)

-- ============================================================
-- Dashboard NUI
-- ============================================================
RegisterNetEvent('dr-realestate:client:openDashboard', function()
    if DashboardOpen then return end
    local dashData = lib.callback.await('dr-realestate:server:getDashboardData', false)
    if not dashData then
        lib.notify({ title = 'Inmobiliaria', description = 'Error al cargar datos del mercado.', type = 'error' })
        return
    end

    DashboardOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'openDashboard',
        data = dashData,
    })
end)

RegisterNUICallback('closeDashboard', function(_, cb)
    DashboardOpen = false
    SetNuiFocus(false, false)
    cb('ok')
end)

-- Cerrar con Escape
CreateThread(function()
    while true do
        Wait(0)
        if DashboardOpen then
            DisableControlAction(0, 1, true)
            DisableControlAction(0, 2, true)
            if IsDisabledControlJustReleased(0, 200) then -- ESC
                DashboardOpen = false
                SetNuiFocus(false, false)
                SendNUIMessage({ action = 'closeDashboard' })
            end
        end
    end
end)
