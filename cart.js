// Stage 5B: public buyer cart and manual checkout. No messages are sent automatically.
(() => {
 const c=window.findsClient, cfg=window.FINDS_CONFIG;
 const esc=x=>String(x??'').replace(/[&<>"']/g,a=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[a]));
 const cities=['Cairo','Giza','Alexandria','Dakahlia','Red Sea','Beheira','Fayoum','Gharbia','Ismailia','Menofia','Minya','Qalyubia','New Valley','Suez','Aswan','Assiut','Beni Suef','Port Said','Damietta','Sharkia','South Sinai','Kafr El Sheikh','Matrouh','Luxor','Qena','North Sinai','Sohag'];
 const requestKey=id=>'finds-checkout-request-'+id, resultKey=id=>'finds-checkout-result-'+id;
 function errorSection(root,message){root.innerHTML=`<section class="stage-dashboard"><h1>CART</h1><p role="status">${esc(message)}</p><p><a href="#/buyer">Sign in or create an account</a> · <a href="#/shops">Browse shops</a></p></section>`}
 async function add(root,id){
  let buyer; try{buyer=await window.FINDS_BUYER.account()}catch{errorSection(root,'Account unavailable. Please try again.');return}
  if(!buyer){sessionStorage.setItem('finds-cart-pending',id);errorSection(root,'Sign in or create a buyer account before adding a piece to your cart.');return}
  sessionStorage.removeItem('finds-cart-pending');
  const {data:product,error:pe}=await c.from('buyer_products').select('id,status').eq('id',id).maybeSingle();
  if(pe||!product||product.status!=='available'){errorSection(root,'This piece is no longer available.');return}
  const {error}=await c.from('finds_carts').insert({buyer_id:buyer.id,product_id:id});
  if(error && error.code!=='23505'){errorSection(root,'Could not add this piece. Please try again.');return}
  location.hash='#/cart';
 }
 async function render(root){
  root.innerHTML='<section class="stage-dashboard"><p>Loading cart…</p></section>';
  let buyer;try{buyer=await window.FINDS_BUYER.account()}catch{errorSection(root,'Account unavailable. Please try again.');return}
  if(!buyer){errorSection(root,'Sign in or create a buyer account to use the cart.');return}
  const {data:items,error}=await c.from('finds_carts').select('product_id,added_at').order('added_at');
  if(error){errorSection(root,'Unable to load your cart. Please try again.');return}
  const ids=(items||[]).map(x=>x.product_id);
  let pieces=[]; if(ids.length){const q=await c.from('buyer_products').select('id,name,price,status,shop_id').in('id',ids);if(q.error){errorSection(root,'Unable to check availability. Please try again.');return}pieces=q.data||[]}
  const unavailable=ids.filter(id=>!pieces.some(p=>p.id===id&&p.status==='available'));
  const remembered=sessionStorage.getItem(requestKey(buyer.id));
  root.innerHTML=`<section class="stage-dashboard"><h1>YOUR CART</h1><p>Pieces are reserved only when checkout succeeds.</p>${ids.length?ids.map(id=>{const p=pieces.find(x=>x.id===id),shop=window.FINDS_DATA.shops.find(s=>s.id===p?.shop_id);return `<article><h2>${esc(p?.name||id)}</h2><p>${esc(shop?.name||'')} · EGP ${esc(p?.price??'—')} · ${unavailable.includes(id)?'<strong>Unavailable</strong>':'Available'}</p><button type="button" class="danger" data-remove="${esc(id)}">Remove</button></article>`}).join(''):'<p>Your cart is empty.</p>'}${unavailable.length?'<p class="stage-warning">Remove unavailable pieces to continue with the rest.</p>':''}${remembered?'<button type="button" class="danger" id="recover">Recover a submitted checkout</button>':''}${ids.length?`<form id="checkout"><h2>CHECKOUT</h2><div class="rows"><label>Name<input name="name" required minlength="2" maxlength="120" autocomplete="name" value="${esc(buyer.name)}"></label><label>Phone<input name="phone" type="tel" required autocomplete="tel" value="${esc(buyer.phone)}"></label><label>City / governorate<select name="city" required><option value="">Choose city</option>${cities.map(x=>`<option>${esc(x)}</option>`).join('')}</select></label></div><div class="rows">${['Area','Street','Building','Floor','Apartment','Landmark'].map(x=>`<label>${x}<input name="${x.toLowerCase()}" required maxlength="150"></label>`).join('')}</div><label><input name="consent" type="checkbox" required> I agree that my name, phone and address are shared with each seller to deliver my orders.</label><button ${unavailable.length?'disabled':''}>Place these orders</button></form>`:''}<p id="cart-feedback" role="status"></p><p><a href="#/shops">Browse shops</a> · <a href="#/buyer">My orders</a></p></section>`;
  const out=root.querySelector('#cart-feedback');
  root.querySelectorAll('[data-remove]').forEach(b=>b.onclick=async()=>{b.disabled=true;const r=await c.from('finds_carts').delete().eq('buyer_id',buyer.id).eq('product_id',b.dataset.remove);if(r.error){out.textContent='Could not remove this piece.';b.disabled=false}else render(root)});
  async function submit(args,button){
   const key=requestKey(buyer.id), rid=sessionStorage.getItem(key)||crypto.randomUUID();sessionStorage.setItem(key,rid);button.disabled=true;out.textContent='Checking availability…';
   try{const {data,error}=await c.rpc('finds_checkout',{request_id:rid,buyer_name:args.name,buyer_phone:args.phone,buyer_city:args.city,buyer_address:args.address,consent:true});if(error)throw error;
    if(data?.unavailable){out.textContent='No orders were placed. Unavailable: '+data.unavailable.map(x=>x.name).join(', ')+'. Remove them to continue.';button.disabled=false;return}
    if(!Array.isArray(data?.orders)||!data.orders.length)throw new Error('No order confirmation received');
    sessionStorage.setItem(resultKey(buyer.id),JSON.stringify({orders:data.orders,checkoutId:data.checkoutId,city:args.city||''}));sessionStorage.removeItem(key);location.hash='#/checkout-confirmation';
   }catch(err){out.textContent='Checkout could not be confirmed. Please retry; the same checkout will not be duplicated.';button.disabled=false}
  }
  const recover=root.querySelector('#recover');if(recover)recover.onclick=()=>submit({name:'',phone:'',city:'',address:''},recover);
  const form=root.querySelector('#checkout');if(form)form.onsubmit=e=>{e.preventDefault();const f=e.currentTarget;const address=['area','street','building','floor','apartment','landmark'].map(k=>`${k[0].toUpperCase()+k.slice(1)}: ${f.elements[k].value.trim()}`).join(', ');submit({name:f.elements.name.value,phone:f.elements.phone.value,city:f.elements.city.value,address},f.querySelector('button'))};
 }
 async function confirmation(root){
  let buyer;try{buyer=await window.FINDS_BUYER.account()}catch{};let result=null;try{if(buyer)result=JSON.parse(sessionStorage.getItem(resultKey(buyer.id))||'null')}catch{}
  if(!result?.orders?.length){root.innerHTML='<section class="stage-dashboard"><h1>CHECKOUT</h1><p>Find your orders in My Orders.</p><a href="#/buyer">My orders</a></section>';return}
  const wa=String(cfg.findsWhatsApp||'').trim(),valid=/^20[0-9]{8,13}$/.test(wa);const message='Hi, this is about my Finds orders: '+result.orders.map(o=>o.orderNumber).join(', ')+'.';
  root.innerHTML=`<section class="stage-dashboard"><h1>ORDERS RECEIVED</h1><p>Save each order number. Each shop confirms its own order.</p>${result.orders.map(o=>`<article><h2>${esc(o.orderNumber)} · ${esc(o.shopName)}</h2><p>${esc(o.productName)} · EGP ${esc(o.price)}</p><p>Expected delivery${result.city?' to '+esc(result.city):''}: ${!o.deliveryDays||o.deliveryDays==='Not specified'?'Seller will confirm':esc(o.deliveryDays)+' days after payment'}</p></article>`).join('')}${valid?`<a class="stage-button" href="https://wa.me/${wa}?text=${encodeURIComponent(message)}" target="_blank" rel="noopener noreferrer">Send these orders on WhatsApp</a>`:''}<p><a href="#/buyer">My orders</a> · <a href="#/shops">Browse shops</a></p></section>`;
 }
 window.FINDS_CART={add,render,confirmation};
})();
