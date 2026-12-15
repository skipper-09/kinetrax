<script lang="ts">
    import { Link, page, router } from '@inertiajs/svelte';
    import AdminLayout from '@/layouts/AdminLayout.svelte';
    import { index as usersIndex } from '@/routes/admin/users';
    import { destroy, store } from '@/routes/admin/users/deactivation';
    import type { AdminUserRow, Paginated } from '@/types';

    let {
        users,
        filters,
    }: {
        users: Paginated<AdminUserRow>;
        filters: { search: string; status: string };
    } = $props();

    // svelte-ignore state_referenced_locally
    let search = $state(filters.search);
    // svelte-ignore state_referenced_locally
    let status = $state(filters.status);

    const currentUserId = $derived(page.props.auth.user?.id);

    function applyFilters(event: SubmitEvent): void {
        event.preventDefault();
        router.get(
            usersIndex.url(),
            { search: search || undefined, status: status || undefined },
            { preserveState: true, replace: true },
        );
    }

    function deactivate(user: AdminUserRow): void {
        if (
            !confirm(
                `Nonaktifkan ${user.name}? Semua sesi aplikasi mobile miliknya akan dicabut.`,
            )
        ) {
            return;
        }

        router.post(store.url(user.id), {}, { preserveScroll: true });
    }

    function reactivate(user: AdminUserRow): void {
        if (!confirm(`Aktifkan kembali ${user.name}?`)) {
            return;
        }

        router.delete(destroy.url(user.id), { preserveScroll: true });
    }

    function formatDate(value: string | null): string {
        return value
            ? new Date(value).toLocaleDateString('id-ID', {
                  day: 'numeric',
                  month: 'short',
                  year: 'numeric',
              })
            : '—';
    }
</script>

<AdminLayout title="Pengguna">
    <form onsubmit={applyFilters} class="mb-4 flex flex-wrap gap-3">
        <input
            type="search"
            bind:value={search}
            placeholder="Cari nama atau email…"
            aria-label="Cari pengguna"
            class="w-72 rounded-md border border-slate-300 bg-white px-3 py-2 text-sm focus:border-emerald-500 focus:ring-2 focus:ring-emerald-200 focus:outline-none"
        />
        <select
            bind:value={status}
            aria-label="Filter status"
            class="rounded-md border border-slate-300 bg-white px-3 py-2 text-sm"
        >
            <option value="">Semua status</option>
            <option value="active">Aktif</option>
            <option value="deactivated">Nonaktif</option>
        </select>
        <button
            type="submit"
            class="rounded-md bg-emerald-600 px-4 py-2 text-sm font-semibold text-white hover:bg-emerald-700"
        >
            Terapkan
        </button>
    </form>

    {#if page.props.errors.user}
        <div
            role="alert"
            class="mb-4 rounded-lg border border-red-200 bg-red-50 px-4 py-3 text-sm text-red-700"
        >
            {page.props.errors.user}
        </div>
    {/if}

    <div class="overflow-hidden rounded-xl border border-slate-200 bg-white">
        {#if users.data.length === 0}
            <p class="px-5 py-12 text-center text-sm text-slate-500">
                Tidak ada pengguna yang cocok dengan filter ini.
            </p>
        {:else}
            <table class="w-full text-left text-sm">
                <thead
                    class="border-b border-slate-200 bg-slate-50 text-xs tracking-wide text-slate-500 uppercase"
                >
                    <tr>
                        <th class="px-5 py-3 font-medium">Nama</th>
                        <th class="px-5 py-3 font-medium">Status</th>
                        <th class="px-5 py-3 font-medium">Perangkat login</th>
                        <th class="px-5 py-3 font-medium">Terdaftar</th>
                        <th class="px-5 py-3"></th>
                    </tr>
                </thead>
                <tbody class="divide-y divide-slate-100">
                    {#each users.data as user (user.id)}
                        <tr>
                            <td class="px-5 py-3">
                                <p class="font-medium">
                                    {user.name}
                                    {#if user.is_admin}
                                        <span
                                            class="ml-1 rounded bg-slate-900 px-1.5 py-0.5 text-[10px] font-semibold text-white uppercase"
                                            >Admin</span
                                        >
                                    {/if}
                                </p>
                                <p class="text-slate-500">{user.email}</p>
                            </td>
                            <td class="px-5 py-3">
                                {#if user.is_active}
                                    <span
                                        class="rounded-full bg-emerald-50 px-2.5 py-1 text-xs font-medium text-emerald-700"
                                        >Aktif</span
                                    >
                                {:else}
                                    <span
                                        class="rounded-full bg-red-50 px-2.5 py-1 text-xs font-medium text-red-700"
                                        >Nonaktif</span
                                    >
                                {/if}
                            </td>
                            <td class="px-5 py-3 tabular-nums"
                                >{user.tokens_count}</td
                            >
                            <td class="px-5 py-3 text-slate-600"
                                >{formatDate(user.created_at)}</td
                            >
                            <td class="px-5 py-3 text-right">
                                {#if user.id !== currentUserId}
                                    {#if user.is_active}
                                        <button
                                            type="button"
                                            onclick={() => deactivate(user)}
                                            class="rounded-md px-3 py-1.5 text-sm font-medium text-red-600 hover:bg-red-50"
                                        >
                                            Nonaktifkan
                                        </button>
                                    {:else}
                                        <button
                                            type="button"
                                            onclick={() => reactivate(user)}
                                            class="rounded-md px-3 py-1.5 text-sm font-medium text-emerald-700 hover:bg-emerald-50"
                                        >
                                            Aktifkan
                                        </button>
                                    {/if}
                                {/if}
                            </td>
                        </tr>
                    {/each}
                </tbody>
            </table>
        {/if}
    </div>

    {#if users.last_page > 1}
        <nav
            class="mt-4 flex items-center justify-between text-sm text-slate-600"
            aria-label="Paginasi"
        >
            <span>
                {users.from}–{users.to} dari {users.total} pengguna
            </span>
            <div class="flex gap-2">
                {#if users.prev_page_url}
                    <Link
                        href={users.prev_page_url}
                        preserveScroll
                        class="rounded-md border border-slate-200 bg-white px-3 py-1.5 hover:bg-slate-100"
                        >Sebelumnya</Link
                    >
                {/if}
                {#if users.next_page_url}
                    <Link
                        href={users.next_page_url}
                        preserveScroll
                        class="rounded-md border border-slate-200 bg-white px-3 py-1.5 hover:bg-slate-100"
                        >Berikutnya</Link
                    >
                {/if}
            </div>
        </nav>
    {/if}
</AdminLayout>
