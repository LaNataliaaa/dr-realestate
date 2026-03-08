(function () {
    'use strict';

    const dashboard = document.getElementById('dashboard');

    // ============================================================
    // NUI Message Handler
    // ============================================================
    window.addEventListener('message', function (event) {
        const msg = event.data;
        if (msg.action === 'openDashboard') {
            openDashboard(msg.data);
        } else if (msg.action === 'closeDashboard') {
            hideDashboard();
        }
    });

    // Close on Escape
    document.addEventListener('keydown', function (e) {
        if (e.key === 'Escape') {
            closeDashboard();
        }
    });

    // ============================================================
    // Open / Close
    // ============================================================
    function openDashboard(data) {
        renderSummary(data);
        renderZoneStats(data.zoneStats || []);
        renderMyProperties(data.myProperties || []);
        renderTransactions(data.recentTransactions || []);
        dashboard.classList.remove('hidden');
    }

    function hideDashboard() {
        dashboard.classList.add('hidden');
    }

    window.closeDashboard = function () {
        hideDashboard();
        fetch('https://dr-realestate/closeDashboard', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({}),
        });
    };

    // ============================================================
    // Helpers
    // ============================================================
    function formatMoney(num) {
        return '$' + (num || 0).toLocaleString('es-ES');
    }

    function getDemandColor(demand) {
        if (demand >= 1.5) return 'var(--accent-green)';
        if (demand >= 1.0) return 'var(--accent-primary)';
        return 'var(--accent-red)';
    }

    function getConditionClass(condition) {
        if (condition >= 70) return 'condition-good';
        if (condition >= 40) return 'condition-mid';
        return 'condition-low';
    }

    function getTypeLabel(type) {
        const labels = {
            residential: 'Residencial',
            commercial: 'Comercial',
            industrial: 'Industrial',
        };
        return labels[type] || type;
    }

    function getTxTypeLabel(type) {
        const labels = { sale: 'Venta', rent: 'Alquiler', build: 'Construcción' };
        return labels[type] || type;
    }

    // ============================================================
    // Render Summary Cards
    // ============================================================
    function renderSummary(data) {
        document.getElementById('totalValue').textContent = formatMoney(data.totalValue);
        document.getElementById('rentalIncome').textContent = formatMoney(data.totalRentalIncome) + '/h';
        document.getElementById('propertyCount').textContent = (data.myProperties || []).length;
    }

    // ============================================================
    // Render Zone Statistics
    // ============================================================
    function renderZoneStats(zones) {
        const container = document.getElementById('zoneStatsContainer');
        if (zones.length === 0) {
            container.innerHTML = '<div class="empty-state"><i class="fas fa-map"></i>No hay datos de zonas</div>';
            return;
        }

        let html = '';
        zones.forEach(function (zone) {
            const demandPercent = Math.min((zone.demand / 3.0) * 100, 100);
            html += '<div class="zone-item">' +
                '<div class="zone-header">' +
                    '<span class="zone-name">' + zone.name + '</span>' +
                    '<span class="zone-type ' + zone.type + '">' + getTypeLabel(zone.type) + '</span>' +
                '</div>' +
                '<div class="zone-stats">' +
                    '<span class="zone-stat"><i class="fas fa-dollar-sign"></i> Precio medio: ' + formatMoney(zone.avgPrice) + '</span>' +
                    '<span class="zone-stat"><i class="fas fa-map-pin"></i> Parcelas: ' + zone.available + '/' + zone.total + '</span>' +
                '</div>' +
                '<div class="demand-bar">' +
                    '<div class="demand-fill" style="width: ' + demandPercent + '%; background: ' + getDemandColor(zone.demand) + ';"></div>' +
                '</div>' +
            '</div>';
        });
        container.innerHTML = html;
    }

    // ============================================================
    // Render My Properties
    // ============================================================
    function renderMyProperties(properties) {
        const container = document.getElementById('myPropertiesContainer');
        if (properties.length === 0) {
            container.innerHTML = '<div class="empty-state"><i class="fas fa-house-circle-xmark"></i>No tienes propiedades</div>';
            return;
        }

        let html = '';
        properties.forEach(function (prop) {
            let badges = '';
            if (!prop.isComplete) badges += '<span class="badge badge-building">' + prop.progress + '%</span>';
            if (prop.forSale) badges += '<span class="badge badge-sale">En Venta</span>';
            if (prop.forRent) badges += '<span class="badge badge-rent">En Alquiler</span>';
            if (prop.hasTenant) badges += '<span class="badge badge-tenant">Inquilino</span>';

            const condClass = getConditionClass(prop.condition);

            html += '<div class="prop-item">' +
                '<div class="prop-info">' +
                    '<div class="prop-name">' + prop.name + badges + '</div>' +
                    '<div class="prop-details">' + (prop.zoneName || '') + '</div>' +
                '</div>' +
                '<div style="text-align: right;">' +
                    '<div class="prop-value">' + formatMoney(prop.marketValue) + '</div>' +
                    '<div class="prop-condition"><div class="condition-fill ' + condClass + '" style="width: ' + prop.condition + '%;"></div></div>' +
                '</div>' +
            '</div>';
        });
        container.innerHTML = html;
    }

    // ============================================================
    // Render Transactions
    // ============================================================
    function renderTransactions(transactions) {
        const tbody = document.getElementById('transactionsBody');
        if (transactions.length === 0) {
            tbody.innerHTML = '<tr><td colspan="4" class="empty-state"><i class="fas fa-receipt"></i>Sin transacciones recientes</td></tr>';
            return;
        }

        let html = '';
        transactions.forEach(function (tx) {
            const date = tx.created_at ? new Date(tx.created_at).toLocaleDateString('es-ES', { day: '2-digit', month: 'short', year: 'numeric' }) : '-';
            html += '<tr>' +
                '<td>' + (tx.property_name || 'Propiedad #' + tx.property_id) + '</td>' +
                '<td><span class="tx-type ' + tx.type + '">' + getTxTypeLabel(tx.type) + '</span></td>' +
                '<td class="tx-amount">' + formatMoney(tx.amount) + '</td>' +
                '<td>' + date + '</td>' +
            '</tr>';
        });
        tbody.innerHTML = html;
    }
})();
