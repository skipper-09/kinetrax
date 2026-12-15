<script lang="ts">
    import AdminLayout from '@/layouts/AdminLayout.svelte';
    import type { AdminStats, ServiceStatus } from '@/types';

    let { stats, services }: { stats: AdminStats; services: ServiceStatus[] } =
        $props();

    const cards = $derived([
        { label: 'Total pengguna', value: stats.total_users },
        { label: 'Akun aktif', value: stats.active_users },
        { label: 'Akun nonaktif', value: stats.deactivated_users },
        { label: 'Baru minggu ini', value: stats.new_users_this_week },
        { label: 'Token API aktif', value: stats.active_tokens },
    ]);

    const statusLabel: Record<ServiceStatus['status'], string> = {
        ok: 'Berjalan',
        down: 'Gangguan',
        not_configured: 'Belum dikonfigurasi',
    };

    const statusClass: Record<ServiceStatus['status'], string> = {
        ok: 'bg-emerald-50 text-emerald-700',
        down: 'bg-red-50 text-red-700',
        not_configured: 'bg-slate-100 text-slate-600',
    };
</script>

<AdminLayout title="Dashboard">
    <section class="grid gap-4 sm:grid-cols-2 lg:grid-cols-5">
        {#each cards as card (card.label)}
            <div class="rounded-xl border border-slate-200 bg-white p-5">
                <p class="text-sm text-slate-500">{card.label}</p>
                <p class="mt-2 text-3xl font-semibold tabular-nums">
                    {card.value.toLocaleString('id-ID')}
                </p>
            </div>
        {/each}
    </section>

    <section class="mt-8">
        <h2 class="mb-3 text-lg font-semibold">Status layanan</h2>
        <div
            class="divide-y divide-slate-200 overflow-hidden rounded-xl border border-slate-200 bg-white"
        >
            {#each services as service (service.name)}
                <div class="flex items-center justify-between px-5 py-4">
                    <div>
                        <p class="font-medium">{service.name}</p>
                        <p class="text-sm text-slate-500">{service.note}</p>
                    </div>
                    <span
                        class="rounded-full px-2.5 py-1 text-xs font-medium {statusClass[
                            service.status
                        ]}"
                    >
                        {statusLabel[service.status]}
                    </span>
                </div>
            {/each}
        </div>
    </section>
</AdminLayout>
