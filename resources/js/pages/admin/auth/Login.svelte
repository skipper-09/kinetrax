<script lang="ts">
    import { Form } from '@inertiajs/svelte';
    import AppHead from '@/components/AppHead.svelte';
    import { store } from '@/routes/admin/login';
</script>

<AppHead title="Login Admin" />

<div class="grid min-h-screen place-items-center bg-slate-50 px-6">
    <div class="w-full max-w-sm">
        <div class="mb-8 flex items-center justify-center gap-2">
            <span
                class="grid size-10 place-items-center rounded-xl bg-emerald-600 text-lg font-bold text-white"
                >K</span
            >
            <span class="text-xl font-semibold tracking-tight"
                >KineTrax Admin</span
            >
        </div>

        <Form
            {...store.form()}
            resetOnError={['password']}
            class="space-y-5 rounded-xl border border-slate-200 bg-white p-6 shadow-sm"
        >
            {#snippet children({ errors, processing })}
                <div>
                    <label
                        for="email"
                        class="mb-1.5 block text-sm font-medium text-slate-700"
                        >Email</label
                    >
                    <input
                        id="email"
                        name="email"
                        type="email"
                        autocomplete="email"
                        required
                        class="w-full rounded-md border border-slate-300 px-3 py-2 text-sm focus:border-emerald-500 focus:ring-2 focus:ring-emerald-200 focus:outline-none"
                    />
                    {#if errors.email}
                        <p class="mt-1.5 text-sm text-red-600">
                            {errors.email}
                        </p>
                    {/if}
                </div>

                <div>
                    <label
                        for="password"
                        class="mb-1.5 block text-sm font-medium text-slate-700"
                        >Password</label
                    >
                    <input
                        id="password"
                        name="password"
                        type="password"
                        autocomplete="current-password"
                        required
                        class="w-full rounded-md border border-slate-300 px-3 py-2 text-sm focus:border-emerald-500 focus:ring-2 focus:ring-emerald-200 focus:outline-none"
                    />
                    {#if errors.password}
                        <p class="mt-1.5 text-sm text-red-600">
                            {errors.password}
                        </p>
                    {/if}
                </div>

                <label class="flex items-center gap-2 text-sm text-slate-600">
                    <input
                        type="checkbox"
                        name="remember"
                        value="1"
                        class="rounded border-slate-300 text-emerald-600"
                    />
                    Ingat saya
                </label>

                <button
                    type="submit"
                    disabled={processing}
                    class="w-full rounded-md bg-emerald-600 px-4 py-2.5 text-sm font-semibold text-white transition hover:bg-emerald-700 disabled:opacity-60"
                >
                    {processing ? 'Memproses…' : 'Masuk'}
                </button>
            {/snippet}
        </Form>
    </div>
</div>
