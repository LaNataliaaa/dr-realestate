# 🏗️ dr-realestate | Construction & Real Estate System

**DiversidadRP** — Sistema de Construcción e Inmobiliaria para FiveM (QBCore)

---

## 🇬🇧 English

### Features
- **Land Purchase** — Buy plots in 6 zones across Los Santos (Vinewood Hills, Vespucci Beach, Downtown LS, La Mesa Industrial, Paleto Bay, Sandy Shores).
- **Construction System** — Build properties phase-by-phase (foundation → structure → walls → roof → interior → finishing). Each phase requires specific materials.
- **7 Property Types** — Small house, medium house, mansion, apartment, commercial space, industrial warehouse, garage.
- **10 Construction Materials** — Cement, bricks, steel beams, wood, glass, wiring, piping, paint, tiles, roof tiles — with prices and weights.
- **Dynamic Market** — Supply/demand-based property valuation. Zone demand fluctuates based on recent sales activity.
- **Rental System** — Rent out completed properties; automatic hourly rent collection with auto-eviction after 3 missed payments.
- **Property Condition** — Properties degrade over time. Renovate to restore condition and market value.
- **NUI Dashboard** — Dark-themed market overview with zone stats, property summary, and recent transactions.
- **Tax System** — 5% tax on all transactions.
- **Player Limits** — Max 5 properties per player.

### Dependencies
| Resource | Purpose |
|---|---|
| `qb-core` | Framework |
| `ox_lib` | Menus, notifications, callbacks, input dialogs |
| `oxmysql` | Database |
| `qb-target` | Interaction zones |

### Installation
1. Copy `dr-realestate` to your resources folder.
2. Run `install.sql` on your database.
3. Add `ensure dr-realestate` to your `server.cfg` (after dependencies).
4. Add construction material items to `qb-core/shared/items.lua`:
   - `cemento`, `ladrillos`, `vigas_acero`, `madera`, `cristal`, `cableado`, `tuberia`, `pintura`, `baldosas`, `tejas`
5. Restart your server.

### Database Tables
| Table | Description |
|---|---|
| `dr_properties` | All properties with owner, type, construction state, condition, market status |
| `dr_property_materials` | Material requirements and delivery tracking per property/phase |
| `dr_construction_zones` | Zones with capacity, land value and demand multipliers |
| `dr_rental_payments` | Rent payment history |
| `dr_property_market_history` | Periodic market snapshots per zone |
| `dr_property_transactions` | All sales, rentals, and construction purchases |

---

## 🇪🇸 Español

### Características
- **Compra de Terrenos** — Compra parcelas en 6 zonas de Los Santos (Vinewood Hills, Vespucci Beach, Downtown LS, La Mesa Industrial, Paleto Bay, Sandy Shores).
- **Sistema de Construcción** — Construye propiedades fase a fase (cimentación → estructura → muros → techo → interior → acabados). Cada fase requiere materiales específicos.
- **7 Tipos de Propiedad** — Casa pequeña, casa mediana, mansión, apartamento, local comercial, nave industrial, garaje.
- **10 Materiales de Construcción** — Cemento, ladrillos, vigas de acero, madera, cristal, cableado, tubería, pintura, baldosas, tejas — con precios y pesos.
- **Mercado Dinámico** — Valoración basada en oferta/demanda. La demanda de zona fluctúa según la actividad de ventas reciente.
- **Sistema de Alquiler** — Alquila propiedades terminadas; cobro automático cada hora con desalojo tras 3 impagos.
- **Condición de Propiedad** — Las propiedades se deterioran con el tiempo. Renueva para restaurar condición y valor de mercado.
- **Panel NUI** — Vista general del mercado con tema oscuro, estadísticas de zona, resumen de propiedades y transacciones recientes.
- **Sistema de Impuestos** — 5% de impuesto en todas las transacciones.
- **Límite por Jugador** — Máximo 5 propiedades por jugador.

### Dependencias
| Recurso | Uso |
|---|---|
| `qb-core` | Framework |
| `ox_lib` | Menús, notificaciones, callbacks, diálogos |
| `oxmysql` | Base de datos |
| `qb-target` | Zonas de interacción |

### Instalación
1. Copia `dr-realestate` a tu carpeta de recursos.
2. Ejecuta `install.sql` en tu base de datos.
3. Añade `ensure dr-realestate` a tu `server.cfg` (después de las dependencias).
4. Añade los items de materiales de construcción a `qb-core/shared/items.lua`:
   - `cemento`, `ladrillos`, `vigas_acero`, `madera`, `cristal`, `cableado`, `tuberia`, `pintura`, `baldosas`, `tejas`
5. Reinicia tu servidor.

### Tablas de Base de Datos
| Tabla | Descripción |
|---|---|
| `dr_properties` | Todas las propiedades con dueño, tipo, estado de construcción, condición, estado en mercado |
| `dr_property_materials` | Requisitos de materiales y seguimiento de entregas por propiedad/fase |
| `dr_construction_zones` | Zonas con capacidad, valor de terreno y multiplicadores de demanda |
| `dr_rental_payments` | Historial de pagos de alquiler |
| `dr_property_market_history` | Instantáneas periódicas del mercado por zona |
| `dr_property_transactions` | Todas las ventas, alquileres y compras de construcción |

---

## License
This resource is provided for use on DiversidadRP. All rights reserved.
