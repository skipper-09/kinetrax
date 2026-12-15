export type AdminUserRow = {
    id: number;
    name: string;
    email: string;
    is_admin: boolean;
    is_active: boolean;
    deactivated_at: string | null;
    tokens_count: number;
    created_at: string | null;
};

export type Paginated<T> = {
    data: T[];
    current_page: number;
    last_page: number;
    per_page: number;
    total: number;
    from: number | null;
    to: number | null;
    prev_page_url: string | null;
    next_page_url: string | null;
};

export type AdminStats = {
    total_users: number;
    active_users: number;
    deactivated_users: number;
    new_users_this_week: number;
    active_tokens: number;
};

export type ServiceStatus = {
    name: string;
    status: 'ok' | 'down' | 'not_configured';
    note: string;
};
