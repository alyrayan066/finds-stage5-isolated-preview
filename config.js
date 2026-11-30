// Public browser configuration. Never put a service-role or admin secret here.
window.FINDS_CONFIG = {
  supabaseUrl: 'https://YOUR_TEST_PROJECT_REF.supabase.co',
  supabaseAnonKey: 'YOUR_TEST_SUPABASE_ANON_KEY',
  // Reference placeholders only; configure SMTP privately in Supabase, never here.
  senderReference: {name: 'Finds', address: 'hello@auth.YOUR_DOMAIN', host: 'smtp.resend.com', port: 465, username: 'resend', password: 'ENTER_PRIVATELY_IN_SUPABASE'}, 
  contactDetails: 'Test contact only',
  // Public InstaPay payment address, supplied by the Finds owner.
  instaPayDetails: '',
  // Egyptian international number, digits only, starting with 20. Leave blank until known.
  findsWhatsApp: '',
  // Admin highlights only; these do not change the 48-hour expiry rule.
  adminOverdueHours: { ordered: 72, inTransit: 72 },
  styles: ['Grunge', 'Coquette', 'Streetwear', '90s Vintage', 'Old Money', 'Y2K'],
  itemTypes: ['Skirts', 'Tops', 'Blouses', 'Dresses', 'Hoodies', 'Trousers', 'T-shirts', 'Jeans', 'Shirts', 'Knitwear', 'Blazers']
};
