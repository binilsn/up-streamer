import { Controller } from "@hotwired/stimulus";
import consumer from "channels/consumer";

export default class extends Controller {
    connect() {
        this.subscription = consumer.subscriptions.create(
            "DashboardMetricsChannel",
            {
                received: (data) => this._update(data),
            },
        );
    }

    disconnect() {
        this.subscription?.unsubscribe();
    }

    _update(data) {
        this._updateElement("metric-ingestion-rate", data.ingestion_rate_kbps);
        this._updateElement("metric-events-per-sec", data.events_per_sec);
        this._updateElement("metric-active-alerts", data.active_alerts);
        this._updateElement("metric-active-services", data.active_services);
        this._updateElement("metric-avg-response-time", data.avg_response_time_ms, (v) => v != null ? v + "ms" : "—");

        // Server checks 24h with human formatting
        const checksEl = document.getElementById("metric-server-checks-24h");
        if (checksEl && data.server_checks_24h !== undefined) {
            checksEl.textContent = this._formatCount(data.server_checks_24h);
        }

        // Services down
        const downEl = document.getElementById("metric-services-down");
        if (downEl && data.services_down !== undefined) {
            if (data.services_down > 0) {
                downEl.textContent = data.services_down;
                downEl.className = downEl.className.replace(/text-on-surface|text-error/g, "text-error");
            } else {
                downEl.textContent = "All Up";
                downEl.className = downEl.className.replace(/text-on-surface|text-error/g, "text-on-surface");
            }
        }

        // Services status label
        const labelEl = document.getElementById("metric-services-status-label");
        if (labelEl && data.services_degraded !== undefined) {
            const color = data.services_down > 0 ? "text-error" : "text-secondary";
            labelEl.className = `flex items-center gap-1 font-body text-[12px] ${color} mb-4`;
            labelEl.innerHTML = data.services_degraded > 0
                ? `<span>${data.services_degraded} degraded</span>`
                : "<span>No issues detected</span>";
        }

        // Cluster status header
        const statusEl = document.getElementById("cluster-status");
        if (statusEl && data.services_down !== undefined) {
            if (data.services_down > 0) {
                statusEl.textContent = "DOWN";
                statusEl.className = "text-error font-semibold";
            } else if (data.services_degraded > 0) {
                statusEl.textContent = "DEGRADED";
                statusEl.className = "text-amber-500 font-semibold";
            } else {
                statusEl.textContent = "HEALTHY";
                statusEl.className = "text-secondary font-semibold";
            }
        }

        this._updateElement("cluster-active-services", data.active_services);

        // Total logs
        const totalLogsEl = document.getElementById("metric-total-logs");
        if (totalLogsEl && data.total_logs_24h !== undefined) {
            totalLogsEl.textContent = this._formatCount(data.total_logs_24h);
        }

        // Total logs trend
        const trendEl = document.getElementById("metric-total-logs-trend");
        if (trendEl && data.total_logs_trend_pct !== undefined) {
            const pct = data.total_logs_trend_pct;
            const sign = pct >= 0 ? "+" : "";
            const icon = pct >= 0 ? "trending_up" : "trending_down";
            const color = pct >= 0 ? "text-secondary-container" : "text-error";
            trendEl.innerHTML = `<span class="material-symbols-outlined text-[16px]">${icon}</span><span>${sign}${pct}% vs last period</span>`;
            trendEl.className = `flex items-center gap-1 font-body text-[12px] ${color} mb-4`;
        }
    }

    _updateElement(id, value, formatter) {
        const el = document.getElementById(id);
        if (el && value !== undefined) {
            el.textContent = formatter ? formatter(value) : value;
        }
    }

    _formatCount(count) {
        if (count >= 1_000_000) {
            return (count / 1_000_000).toFixed(1) + "M";
        } else if (count >= 1_000) {
            return (count / 1_000).toFixed(1) + "K";
        }
        return count.toString();
    }
}
