<script lang="ts">
    import { Link, page, router } from '@inertiajs/svelte';
    import type { Snippet } from 'svelte';
    import AppHead from '@/components/AppHead.svelte';
    import { cn } from '@/lib/utils';
    import { dashboard, logout } from '@/routes/admin';
    import { index as usersIndex } from '@/routes/admin/users';

    let { title, children }: { title: string; children: Snippet } = $props();

    const navigation = [
        { label: 'Dashboard', href: dashboard.url(), match: /^\/admin\/?$/ },
        { label: 'Pengguna', href: usersIndex.url(), match: /^\/admin\/users/ },
    ];

    const currentPath = $derived(page.url.split('?')[0]);
    const toast = $derived(page.flash.toast);

    function signOut(): void {
        router.post(logout.url());
    }
</script>

<AppHead {title} />

<div class="min-h-screen bg-slate-50 text-slate-900">
    <header class="border-b border-slate-200 bg-white">
        <div
            class="mx-auto flex max-w-6xl items-center justify-between gap-6 px-6 py-4"
        >
            <div class="flex items-center gap-8">
                <Link
                    href={dashboard.url()}
                    class="flex items-center gap-2 font-semibold tracking-tight"
                >
                    <span
                        class="grid size-8 place-items-center rounded-lg bg-emerald-600 text-sm font-bold text-white"
                        >K</span
                    >
                    KineTrax <span class="text-slate-400">Admin</span>
                </Link>
                <nav class="flex gap-1">
                    {#each navigation as item (item.href)}
                        <Link
                            href={item.href}
                            class={cn(
                                'rounded-md px-3 py-2 text-sm font-medium transition',
                                item.match.test(currentPath)
                                    ? 'bg-emerald-50 text-emerald-700'
                                    : 'text-slate-600 hover:bg-slate-100',
                            )}
                        >
                            {item.label}
                        </Link>
                    {/each}
                </nav>
            </div>
            <div class="flex items-center gap-4 text-sm">
                <span class="text-slate-600">{page.props.auth.user?.name}</span>
                <button
                    type="button"
                    onclick={signOut}
                    class="rounded-md border border-slate-200 px-3 py-1.5 font-medium text-slate-700 hover:bg-slate-100"
                >
                    Keluar
                </button>
            </div>
        </div>
    </header>

    <main class="mx-auto max-w-6xl px-6 py-8">
        {#if toast}
            <div
                role="status"
                class="mb-6 rounded-lg border border-emerald-200 bg-emerald-50 px-4 py-3 text-sm text-emerald-800"
            >
                {toast}
            </div>
        {/if}

        <h1 class="mb-6 text-2xl font-semibold tracking-tight">{title}</h1>

        {@render children()}
    </main>
</div>
