// Public browser configuration. Never put a service-role or admin secret here.
window.FINDS_CONFIG = {
  // Public anonymous API key for the isolated synthetic-data test project only.
  supabaseUrl: 'https://mksojjqyecfqoylbdwwe.supabase.co',
  supabaseAnonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1rc29qanF5ZWNmcW95bGJkd3dlIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYwNjI5OTgsImV4cCI6MjExMTYzODk5OH0.9rMdOditXkhci7u_J11dfNIQfxtHaFTw2V8SgOgArIs',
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
