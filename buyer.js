// Public buyer accounts. Seller roles are separate and never assigned here.
(() => {
 const c=window.findsClient;
 const esc=x=>String(x??'').replace(/[&<>"']/g,a=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[a]));
 const redirect=kind=>location.origin+location.pathname+'?finds_buyer='+kind;
 const labels={received:'Received',confirmed:'Confirmed',in_transit:'In transit',cancelled:'Cancelled',sold:'Sold'};
 async function account(){
  const {data:{session},error}=await c.auth.getSession(); if(error||!session)return null;
  const {data,error:e}=await c.from('buyer_accounts').select('id,name,phone').eq('id',session.user.id).maybeSingle();
  if(e)throw e; return data;
 }
 async function render(root,route){
  root.innerHTML='<section class="stage-dashboard"><p>Loading…</p></section>';
  const {data:{session}}=await c.auth.getSession();
  if(route==='buyer-reset'){
   root.innerHTML=`<section class="stage-dashboard"><h1>RESET PASSWORD</h1>${session?'<form id="reset"><label>New password<input name="password" type="password" minlength="8" required autocomplete="new-password"></label><button>Save password</button><p role="status"></p></form>':'<p>This reset link is invalid or expired. Request a new one from buyer login.</p><a href="#/buyer">Buyer login</a>'}</section>`;
   const leaveReset=()=>{window.FINDS_BUYER_RETURN='';window.FINDS_INVITE_RETURN=false;history.replaceState(null,'',location.pathname+'#/buyer');render(root,'buyer')};
   const f=root.querySelector('#reset');if(f)f.onsubmit=async e=>{e.preventDefault();const {error}=await c.auth.updateUser({password:f.elements.password.value});if(error){f.querySelector('[role=status]').textContent=error.message;return}leaveReset()};else root.querySelector('a').onclick=e=>{e.preventDefault();leaveReset()};return;
  }
  let buyer=null;try{buyer=await account()}catch{root.innerHTML='<section class="stage-dashboard"><h1>ACCOUNT UNAVAILABLE</h1><p>Please try again later.</p></section>';return}
  if(session&&!buyer){root.innerHTML='<section class="stage-dashboard"><h1>BUYER ACCOUNT</h1><p>You are signed in as a seller or admin. Sign out before using a buyer account.</p><button id="out">Sign out</button></section>';root.querySelector('#out').onclick=async()=>{await c.auth.signOut();render(root,'buyer')};return}
  if(!buyer){
   root.innerHTML=`<section class="stage-dashboard"><h1>BUYER ACCOUNT</h1><form id="login"><label>Email<input name="email" type="email" required autocomplete="email"></label><label>Password<input name="password" type="password" required autocomplete="current-password"></label><button>Sign in</button><button type="button" class="danger" id="forgot">Forgot password?</button></form><h2>CREATE AN ACCOUNT</h2><form id="signup"><label>Name<input name="name" required minlength="2" maxlength="120" autocomplete="name"></label><label>Phone<input name="phone" type="tel" required autocomplete="tel" placeholder="8–15 digits"></label><label>Email<input name="email" type="email" required autocomplete="email"></label><label>Password<input name="password" type="password" minlength="8" required autocomplete="new-password"></label><button>Create account</button></form><p id="message" role="status"></p></section>`;
   const msg=root.querySelector('#message'),login=root.querySelector('#login'),signup=root.querySelector('#signup');
   login.onsubmit=async e=>{e.preventDefault();const {error}=await c.auth.signInWithPassword({email:login.elements.email.value.trim(),password:login.elements.password.value});if(error){msg.textContent='Unable to sign in. Check your email and password.';return}render(root,'buyer')};
   root.querySelector('#forgot').onclick=async()=>{const email=login.elements.email;if(!email.value||!email.validity.valid){email.reportValidity();return}const {error}=await c.auth.resetPasswordForEmail(email.value.trim(),{redirectTo:redirect('reset')});msg.textContent=error?'Unable to request reset. Please try again.':'If the account exists, a reset email is on its way.'};
   signup.onsubmit=async e=>{e.preventDefault();const name=signup.elements.name.value.trim(),phone=signup.elements.phone.value.replace(/[^0-9+]/g,'');if(name.length<2||!/^\+?[0-9]{8,15}$/.test(phone)){msg.textContent='Enter a valid name and phone number (8–15 digits).';return}const button=signup.querySelector('button');button.disabled=true;const {data,error}=await c.auth.signUp({email:signup.elements.email.value.trim(),password:signup.elements.password.value,options:{data:{finds_account_type:'buyer',name,phone},emailRedirectTo:redirect('confirm')}});button.disabled=false;if(error){msg.textContent='Unable to create account. Check your details and try again.';return}if(data.session){render(root,'buyer');return}msg.textContent='If signup is available for this email, check your inbox to confirm your account.'};return;
  }
  const pending=sessionStorage.getItem('finds-cart-pending');
  if(pending){location.hash='#/cart/add/'+encodeURIComponent(pending);return}
  const {data:orders,error}=await c.rpc('finds_my_orders');
  const groups=new Map();for(const o of orders||[]){const key=o.checkout_id||'single:'+o.order_number;if(!groups.has(key))groups.set(key,[]);groups.get(key).push(o)}
  const markup=[...groups.values()].map(group=>`<div class="stage-panel"><h2>${group[0].checkout_id?'CHECKOUT':'SINGLE ORDER'}</h2>${group.map(o=>`<article><h3>${esc(o.order_number)} · ${esc(o.shop_name)}</h3><p>${esc(o.product_name)} · EGP ${esc(o.price)} · ${esc(labels[o.status]||o.status)}</p><p>Delivery: ${!o.delivery_days||o.delivery_days==='Not specified'?'Seller will confirm':esc(o.delivery_days)+' days after payment'}</p></article>`).join('')}</div>`).join('');
  root.innerHTML=`<section class="stage-dashboard"><h1>MY ORDERS</h1><p>Signed in as ${esc(buyer.name)} · ${esc(buyer.phone)}</p><button class="danger" id="out">Sign out</button>${error?'<p>Unable to load orders. Please try again.</p>':markup||'<p>You have no account orders yet.</p>'}<p><a href="#/cart">Your cart</a> · <a href="#/shops">Browse shops</a> · <a href="#/track">Track a guest order</a></p></section>`;
  root.querySelector('#out').onclick=async()=>{await c.auth.signOut();render(root,'buyer')};
 }
 window.FINDS_BUYER={account,render};
})();
