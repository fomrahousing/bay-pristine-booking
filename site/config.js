// Supabase connection for the live site.
// Both values are safe to publish: the key is the project's *publishable* (anon) key,
// and the database rules (supabase/schema.sql) decide what it can do.
// Find them in Supabase: Project Settings -> API (Project URL, Publishable key).
// Leave them empty and the page shows "online booking is not switched on yet".
window.BP_CONFIG = {
  url: 'https://wjanltrvnnbolmkzpezy.supabase.co',
  key: 'sb_publishable_cYr9UazUQSpGWJivgJsZwg_NkBDxTLw'
};
