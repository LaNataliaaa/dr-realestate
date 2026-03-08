-- ============================================================
-- dr-realestate | DiversidadRP
-- Sistema de Construcción e Inmobiliaria
-- ============================================================

CREATE TABLE IF NOT EXISTS `dr_construction_zones` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `zone_name` VARCHAR(100) NOT NULL,
    `zone_type` ENUM('residential', 'commercial', 'industrial') NOT NULL DEFAULT 'residential',
    `coords` TEXT NOT NULL,
    `size` FLOAT NOT NULL DEFAULT 100.0,
    `max_properties` INT NOT NULL DEFAULT 10,
    `current_properties` INT NOT NULL DEFAULT 0,
    `land_value_multiplier` FLOAT NOT NULL DEFAULT 1.0,
    `demand_multiplier` FLOAT NOT NULL DEFAULT 1.0,
    INDEX `idx_zone_type` (`zone_type`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dr_properties` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `owner_citizenid` VARCHAR(50) DEFAULT NULL,
    `property_type` VARCHAR(50) NOT NULL,
    `name` VARCHAR(150) NOT NULL,
    `zone` INT NOT NULL,
    `coords` TEXT NOT NULL,
    `construction_progress` INT NOT NULL DEFAULT 0,
    `construction_phase` VARCHAR(50) DEFAULT 'foundation',
    `materials_used` JSON DEFAULT NULL,
    `is_complete` TINYINT(1) NOT NULL DEFAULT 0,
    `for_sale` TINYINT(1) NOT NULL DEFAULT 0,
    `sale_price` INT NOT NULL DEFAULT 0,
    `for_rent` TINYINT(1) NOT NULL DEFAULT 0,
    `rent_price` INT NOT NULL DEFAULT 0,
    `tenant_citizenid` VARCHAR(50) DEFAULT NULL,
    `condition` INT NOT NULL DEFAULT 100,
    `market_value` INT NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX `idx_owner` (`owner_citizenid`),
    INDEX `idx_zone` (`zone`),
    INDEX `idx_for_sale` (`for_sale`),
    INDEX `idx_for_rent` (`for_rent`),
    INDEX `idx_tenant` (`tenant_citizenid`),
    CONSTRAINT `fk_property_zone` FOREIGN KEY (`zone`) REFERENCES `dr_construction_zones`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dr_property_materials` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `property_id` INT NOT NULL,
    `material_name` VARCHAR(50) NOT NULL,
    `required_qty` INT NOT NULL DEFAULT 0,
    `delivered_qty` INT NOT NULL DEFAULT 0,
    INDEX `idx_property` (`property_id`),
    CONSTRAINT `fk_material_property` FOREIGN KEY (`property_id`) REFERENCES `dr_properties`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dr_rental_payments` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `property_id` INT NOT NULL,
    `tenant_citizenid` VARCHAR(50) NOT NULL,
    `amount` INT NOT NULL DEFAULT 0,
    `paid_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX `idx_rental_property` (`property_id`),
    INDEX `idx_rental_tenant` (`tenant_citizenid`),
    CONSTRAINT `fk_rental_property` FOREIGN KEY (`property_id`) REFERENCES `dr_properties`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dr_property_market_history` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `zone` INT NOT NULL,
    `avg_price` INT NOT NULL DEFAULT 0,
    `total_sales` INT NOT NULL DEFAULT 0,
    `recorded_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX `idx_market_zone` (`zone`),
    CONSTRAINT `fk_market_zone` FOREIGN KEY (`zone`) REFERENCES `dr_construction_zones`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `dr_property_transactions` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `property_id` INT NOT NULL,
    `buyer_citizenid` VARCHAR(50) DEFAULT NULL,
    `seller_citizenid` VARCHAR(50) DEFAULT NULL,
    `type` ENUM('sale', 'rent', 'build') NOT NULL,
    `amount` INT NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX `idx_tx_property` (`property_id`),
    INDEX `idx_tx_buyer` (`buyer_citizenid`),
    INDEX `idx_tx_seller` (`seller_citizenid`),
    CONSTRAINT `fk_tx_property` FOREIGN KEY (`property_id`) REFERENCES `dr_properties`(`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ============================================================
-- Datos iniciales: Zonas de construcción
-- ============================================================
INSERT INTO `dr_construction_zones` (`zone_name`, `zone_type`, `coords`, `size`, `max_properties`, `land_value_multiplier`, `demand_multiplier`) VALUES
('Vinewood Hills', 'residential', '{"x": -1535.0, "y": 592.0, "z": 120.0}', 200.0, 8, 2.5, 1.8),
('Vespucci Beach', 'residential', '{"x": -1220.0, "y": -1554.0, "z": 4.0}', 150.0, 10, 1.8, 1.5),
('Downtown LS', 'commercial', '{"x": -250.0, "y": -900.0, "z": 31.0}', 180.0, 12, 2.0, 2.0),
('La Mesa Industrial', 'industrial', '{"x": 720.0, "y": -1070.0, "z": 22.0}', 250.0, 15, 0.8, 1.0),
('Paleto Bay', 'residential', '{"x": -275.0, "y": 6225.0, "z": 31.0}', 300.0, 20, 0.5, 0.6),
('Sandy Shores', 'residential', '{"x": 1875.0, "y": 3750.0, "z": 33.0}', 250.0, 18, 0.4, 0.5);
