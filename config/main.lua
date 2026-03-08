Config = {}

-- ============================================================
-- Oficina de Construcción (punto de interacción principal)
-- ============================================================
Config.ConstructionOffice = {
    coords = vector4(-250.36, -964.36, 31.22, 70.0),
    blip = {
        sprite = 475,
        color = 47,
        scale = 0.8,
        label = 'Oficina de Inmobiliaria',
    },
}

-- ============================================================
-- Tipos de propiedad
-- ============================================================
Config.PropertyTypes = {
    casa_pequena = {
        label = 'Casa Pequeña',
        basePrice = 150000,
        constructionPhases = { 'foundation', 'structure', 'walls', 'roof', 'interior', 'finishing' },
        maxCondition = 100,
        size = 'small',
        icon = 'house',
        blipSprite = 40,
        blipColor = 2,
    },
    casa_mediana = {
        label = 'Casa Mediana',
        basePrice = 350000,
        constructionPhases = { 'foundation', 'structure', 'walls', 'roof', 'interior', 'finishing' },
        maxCondition = 100,
        size = 'medium',
        icon = 'house',
        blipSprite = 40,
        blipColor = 3,
    },
    mansion = {
        label = 'Mansión',
        basePrice = 1200000,
        constructionPhases = { 'foundation', 'structure', 'walls', 'roof', 'interior', 'finishing' },
        maxCondition = 100,
        size = 'large',
        icon = 'house-chimney',
        blipSprite = 40,
        blipColor = 5,
    },
    apartamento = {
        label = 'Apartamento',
        basePrice = 200000,
        constructionPhases = { 'foundation', 'structure', 'walls', 'interior', 'finishing' },
        maxCondition = 100,
        size = 'small',
        icon = 'building',
        blipSprite = 475,
        blipColor = 3,
    },
    local_comercial = {
        label = 'Local Comercial',
        basePrice = 500000,
        constructionPhases = { 'foundation', 'structure', 'walls', 'roof', 'interior', 'finishing' },
        maxCondition = 100,
        size = 'medium',
        icon = 'store',
        blipSprite = 52,
        blipColor = 47,
    },
    nave_industrial = {
        label = 'Nave Industrial',
        basePrice = 800000,
        constructionPhases = { 'foundation', 'structure', 'walls', 'roof', 'finishing' },
        maxCondition = 100,
        size = 'large',
        icon = 'warehouse',
        blipSprite = 473,
        blipColor = 40,
    },
    garaje = {
        label = 'Garaje',
        basePrice = 75000,
        constructionPhases = { 'foundation', 'structure', 'roof', 'finishing' },
        maxCondition = 100,
        size = 'small',
        icon = 'warehouse',
        blipSprite = 357,
        blipColor = 4,
    },
}

-- ============================================================
-- Fases de Construcción
-- ============================================================
Config.ConstructionPhases = {
    foundation = {
        label = 'Cimentación',
        durationMinutes = 30,
        progressPercent = 15,
        materialRequirements = {
            cemento  = 50,
            vigas_acero = 20,
        },
    },
    structure = {
        label = 'Estructura',
        durationMinutes = 45,
        progressPercent = 20,
        materialRequirements = {
            vigas_acero = 40,
            cemento     = 30,
            madera      = 15,
        },
    },
    walls = {
        label = 'Muros y Paredes',
        durationMinutes = 40,
        progressPercent = 20,
        materialRequirements = {
            ladrillos = 80,
            cemento   = 25,
            tuberia   = 10,
            cableado  = 10,
        },
    },
    roof = {
        label = 'Techo',
        durationMinutes = 35,
        progressPercent = 15,
        materialRequirements = {
            tejas       = 60,
            madera      = 20,
            vigas_acero = 10,
        },
    },
    interior = {
        label = 'Interior',
        durationMinutes = 50,
        progressPercent = 20,
        materialRequirements = {
            baldosas = 40,
            cableado = 15,
            tuberia  = 15,
            cristal  = 20,
            madera   = 10,
        },
    },
    finishing = {
        label = 'Acabados',
        durationMinutes = 30,
        progressPercent = 10,
        materialRequirements = {
            pintura  = 30,
            cristal  = 10,
            baldosas = 10,
        },
    },
}

-- ============================================================
-- Materiales de Construcción
-- ============================================================
Config.Materials = {
    cemento     = { label = 'Cemento',       price = 120, weight = 50  },
    ladrillos   = { label = 'Ladrillos',     price = 45,  weight = 30  },
    vigas_acero = { label = 'Vigas de Acero', price = 350, weight = 100 },
    madera      = { label = 'Madera',        price = 60,  weight = 25  },
    cristal     = { label = 'Cristal',       price = 200, weight = 15  },
    cableado    = { label = 'Cableado',      price = 80,  weight = 10  },
    tuberia     = { label = 'Tubería',       price = 90,  weight = 20  },
    pintura     = { label = 'Pintura',       price = 55,  weight = 12  },
    baldosas    = { label = 'Baldosas',      price = 70,  weight = 35  },
    tejas       = { label = 'Tejas',         price = 65,  weight = 40  },
}

-- ============================================================
-- Zonas (referencia para el cliente; datos reales en DB)
-- ============================================================
Config.Zones = {
    { id = 1, name = 'Vinewood Hills',    type = 'residential', coords = vector3(-1535.0, 592.0, 120.0), landValue = 2.5, demand = 1.8 },
    { id = 2, name = 'Vespucci Beach',    type = 'residential', coords = vector3(-1220.0, -1554.0, 4.0), landValue = 1.8, demand = 1.5 },
    { id = 3, name = 'Downtown LS',       type = 'commercial',  coords = vector3(-250.0, -900.0, 31.0),  landValue = 2.0, demand = 2.0 },
    { id = 4, name = 'La Mesa Industrial', type = 'industrial',  coords = vector3(720.0, -1070.0, 22.0),  landValue = 0.8, demand = 1.0 },
    { id = 5, name = 'Paleto Bay',        type = 'residential', coords = vector3(-275.0, 6225.0, 31.0),  landValue = 0.5, demand = 0.6 },
    { id = 6, name = 'Sandy Shores',      type = 'residential', coords = vector3(1875.0, 3750.0, 33.0),  landValue = 0.4, demand = 0.5 },
}

-- ============================================================
-- Configuración del Mercado
-- ============================================================
Config.MarketConfig = {
    updateIntervalMinutes = 60,
    conditionDecayPerDay  = 2,
    renovationCostMultiplier = 0.15,
    maxPropertiesPerPlayer = 5,
    taxRate = 0.05,
    missedPaymentsToEvict = 3,
    rentCollectionIntervalMinutes = 60,
}
