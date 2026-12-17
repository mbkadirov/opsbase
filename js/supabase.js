import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4'

const SUPABASE_URL = 'https://njakbmroejvnasvjzefl.supabase.co';
const SUPABASE_KEY = 'sb_publishable_O6asBhYcFBFUTkwCtNILXQ_pF-nzmVJ';

// The signed-in user's session is sent with every request, so the database's
// access rules (see migrations/002_users_and_roles.sql) decide what each person sees.
export const supabase = createClient(SUPABASE_URL, SUPABASE_KEY, {
  auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true }
});

const check = ({ data, error }) => { if (error) throw new Error(error.message); return data; };
const SITE = window.location.origin;

export const auth = {
  async session() { return check(await supabase.auth.getSession()).session; },
  onChange(fn) { return supabase.auth.onAuthStateChange(fn); },
  async signIn(email, password) { return check(await supabase.auth.signInWithPassword({ email, password })); },
  async signUp(email, password, fullName) {
    return check(await supabase.auth.signUp({ email, password, options: { data: { full_name: fullName }, emailRedirectTo: SITE } }));
  },
  async sendLink(email) { return check(await supabase.auth.signInWithOtp({ email, options: { shouldCreateUser: false, emailRedirectTo: SITE } })); },
  async sendReset(email) { return check(await supabase.auth.resetPasswordForEmail(email, { redirectTo: SITE })); },
  async setPassword(password) { return check(await supabase.auth.updateUser({ password })); },
  async signOut() { return check(await supabase.auth.signOut()); }
};

export const db = {
  async getStores() {
    return check(await supabase.from('stores').select('*').order('account').order('id'));
  },
  async addStore(store) { return check(await supabase.from('stores').insert(store).select()); },
  async toggleActive(id, active) { return check(await supabase.from('stores').update({ active }).eq('id', id).select()); },

  async getIssues() {
    return check(await supabase.from('issues').select('*').order('date', { ascending: false }).order('created_at', { ascending: false }));
  },
  async addIssue(issue) { return check(await supabase.from('issues').insert(issue).select()); },
  async updateIssue(id, patch) { return check(await supabase.from('issues').update(patch).eq('id', id).select()); },
  async deleteIssue(id) {
    const rows = check(await supabase.from('issues').delete().eq('id', id).select('id'));
    if (!rows.length) throw new Error('not allowed');
  },

  async resolveIssue(id, note) { return check(await supabase.rpc('resolve_issue', { p_issue: id, p_note: note })); },
  async reviewIssue(id, approve, note = '') { return check(await supabase.rpc('review_issue', { p_issue: id, p_approve: approve, p_note: note })); },
  async invalidateIssue(id, note) { return check(await supabase.rpc('invalidate_issue', { p_issue: id, p_note: note })); },
  async reopenIssue(id, note = '') { return check(await supabase.rpc('reopen_issue', { p_issue: id, p_note: note })); },
  async addComment(id, body) { return check(await supabase.rpc('add_issue_comment', { p_issue: id, p_body: body })); },
  async getComments(id) {
    return check(await supabase.from('issue_comments').select('*').eq('issue_id', id).order('created_at'));
  },

  async getTasks() {
    return check(await supabase.from('tasks').select('*').order('status').order('due_date', { ascending: true, nullsFirst: false }).order('created_at'));
  },
  async addTask(task) { return check(await supabase.from('tasks').insert(task).select()); },
  async updateTask(id, patch) {
    const rows = check(await supabase.from('tasks').update(patch).eq('id', id).select('id'));
    if (!rows.length) throw new Error('not allowed');
  },
  async getTaskLog() { return check(await supabase.from('task_log').select('*').order('done_at', { ascending: false }).limit(500)); },
  async deleteTask(id) {
    const rows = check(await supabase.from('tasks').delete().eq('id', id).select('id'));
    if (!rows.length) throw new Error('not allowed');
  },
  async completeTask(id, note = '') { return check(await supabase.rpc('complete_task', { p_task: id, p_note: note })); },
  async reviewTask(logId, action, note = '', category = 'Cleaning') {
    return check(await supabase.rpc('review_task', { p_log: logId, p_action: action, p_note: note, p_category: category }));
  },
  async notifyCalendarImport(user, store, count, month) {
    return check(await supabase.rpc('notify_calendar_import', { p_user: user, p_store: store, p_count: count, p_month: month }));
  },
  async reopenTask(id) { return check(await supabase.rpc('reopen_task', { p_task: id })); },

  async getSupplyItems() { return check(await supabase.from('supply_items').select('*').eq('active', true).order('sort').order('name')); },
  async getSupplyOrders() { return check(await supabase.from('supply_orders').select('*').order('created_at', { ascending: false }).limit(300)); },
  async getReceivers() { return check(await supabase.from('store_receivers').select('*')); },
  async saveReceiver(row) { return check(await supabase.from('store_receivers').upsert({ ...row, updated_at: new Date().toISOString() }).select()); },
  async submitSupplyOrder(store, items, note, orderId = null) {
    return check(await supabase.rpc('submit_supply_order', { p_store: store, p_items: items, p_note: note, p_order: orderId }));
  },
  async rejectSupplyOrder(id, note) { return check(await supabase.rpc('reject_supply_order', { p_order: id, p_note: note })); },
  async approveSupplyOrder(id, pdf = null) { return check(await supabase.rpc('approve_supply_order', pdf ? { p_order: id, p_pdf: pdf } : { p_order: id })); },
  async uploadOrderPdf(name, file) { return check(await supabase.storage.from('supply-orders').upload(name, file, { contentType: 'application/pdf' })).path; },
  orderPdfUrl(path) {
    // The live app shows PDFs at its own address (see vercel.json); test copies use the storage address.
    return SITE === 'https://opsbase-eight.vercel.app' ? `${SITE}/orders/${path}` : supabase.storage.from('supply-orders').getPublicUrl(path).data.publicUrl;
  },
  async confirmSupplyOrderSent(id) { return check(await supabase.rpc('confirm_supply_order_sent', { p_order: id })); },
  async getOrderTestTo() { return check(await supabase.from('supply_settings').select('value').eq('key', 'order_test_to').maybeSingle())?.value || ''; },
  async setOrderTestTo(value) { return check(await supabase.from('supply_settings').upsert({ key: 'order_test_to', value }).select()); },

  async myProfile(uid) { return check(await supabase.from('profiles').select('*').eq('id', uid).maybeSingle()); },
  async setMyName(name) { return check(await supabase.rpc('set_my_name', { new_name: name })); },
  async getProfiles() { return check(await supabase.from('profiles').select('*').order('created_at')); },
  async setRole(id, role) {
    const rows = check(await supabase.from('profiles').update({ role }).eq('id', id).select('id'));
    if (!rows.length) throw new Error('not allowed');
  },
  async getAssignments() { return check(await supabase.from('store_assignments').select('*')); },
  async setAssignments(userId, storeIds) {
    check(await supabase.from('store_assignments').delete().eq('user_id', userId));
    if (storeIds.length) check(await supabase.from('store_assignments').insert(storeIds.map((store_id) => ({ user_id: userId, store_id }))));
  }
};
