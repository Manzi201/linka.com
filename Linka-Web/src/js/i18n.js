import { buyingGuideTranslations } from './i18n-buying-guides.js';
import { catalogTranslations } from './i18n-catalog.js';

// Linka has its own locale system. Prevent Chrome/Google Translate from
// wrapping or translating this UI and triggering a browser translation banner.
document.documentElement.setAttribute('translate', 'no');
document.documentElement.classList.add('notranslate');
let googleNotranslate = document.querySelector('meta[name="google"][content="notranslate"]');
if (!googleNotranslate) {
  googleNotranslate = document.createElement('meta');
  googleNotranslate.name = 'google';
  googleNotranslate.content = 'notranslate';
  document.head.appendChild(googleNotranslate);
}

const translations = {
  rw: {
    'Home': 'Ahabanza',
    'Feed': 'Ibyasangiwe',
    'Marketplace': 'Isoko',
    'Real Estate': 'Amazu n\'ibibanza',
    'Services': 'Serivisi',
    'Chat': 'Ubutumwa',
    'Profile': 'Umwirondoro',
    'My profile': 'Umwirondoro wanjye',
    'Sign Out': 'Sohoka',
    'Sign in': 'Injira',
    'Sign In': 'Injira',
    'Get Started': 'Tangira',
    'Sign up with Google': 'Iyandikishe na Google',
    'Continue with Google': 'Komeza na Google',
    'By continuing you agree to Linka\'s Terms & Privacy Policy.': 'Ukomeje wemera Amabwiriza n’Politiki y’Ibanga ya Linka.',
    'Full Name': 'Amazina yose',
    'Your full name': 'Amazina yawe yose',
    'Username': 'Izina ukoresha',
    'Bio': 'Ibisobanuro byawe',
    'Tell people about yourself...': 'Bwira abandi ibyerekeyeweho...',
    'Phone (WhatsApp)': 'Telefoni (WhatsApp)',
    'Change photo': 'Hindura ifoto',
    'Save Changes': 'Bika impinduka',
    'Loading': 'Birimo gutegurwa',
    'Loading...': 'Birimo gutegurwa...',
    'Apply to Become a Seller': 'Saba kuba umucuruzi',
    'Seller Account Pricing': 'Igiciro cya konti y’umucuruzi',
    'WhatsApp Number *': 'Nimero ya WhatsApp *',
    'one-time': 'by’igihe kimwe',
    'RWF/month': 'RWF ku kwezi',
    'After 15 days you\'ll be asked to pay to continue. Trial accounts cannot access promoted listings.': 'Nyuma y’iminsi 15 uzasabwa kwishyura kugira ngo ukomeze. Konti z’igerageza ntizabona amatangazo yamamajwe.',
    '10,000 RWF setup + 5,000 RWF/month. Full access including promotions and featured placement.': '10,000 RWF yo gutangira + 5,000 RWF ku kwezi. Uburenganzira bwose harimo iyamamaza no kwerekanwa imbere.',
    'Setup fee:': 'Amafaranga yo gutangira:',
    'Monthly:': 'Buri kwezi:',
    'Free trial:': 'Igerageza ry’ubuntu:',
    '15 days (no charge)': 'Iminsi 15 (nta mafaranga)',
    'Payment via MTN MoMo / Airtel Money to admin account shown after approval.': 'Kwishyura bikozwe kuri MTN MoMo / Airtel Money kuri konti y’ubuyobozi izerekanwa nyuma yo kwemezwa.',
    'Business Name *': 'Izina ry’ubucuruzi *',
    'Your shop or business name': 'Izina ry’iduka cyangwa ubucuruzi bwawe',
    'Business Type *': 'Ubwoko bw’ubucuruzi *',
    'Select type': 'Hitamo ubwoko',
    'Food & Beverages': 'Ibiribwa n’ibinyobwa',
    'Tell us about your business': 'Dutubere ubucuruzi bwawe',
    'What do you sell? How long have you been in business?': 'Ugura iki? Umaze igihe kingana iki muri ubu bucuruzi?',
    'Start Option *': 'Uburyo bwo gutangira *',
    'Start with 15-day FREE trial': 'Tangira n’igerageza ry’iminsi 15 ku buntu',
    'After 15 days you\'ll be asked to pay to continue. Trial accounts cannot access promoted listings.': 'Nyuma y’iminsi 15 uzasabwa kwishyura kugira ngo ukomeze. Konti z’igerageza ntizabona amatangazo yamamajwe.',
    'Start as Verified Seller (Paid)': 'Tangira nk’umucuruzi wemejwe (wishyura)',
    '10,000 RWF setup + 5,000 RWF/month. Full access including promotions and featured placement.': '10,000 RWF yo gutangira + 5,000 RWF ku kwezi. Ufite uburyo bwose harimo iyamamaza no kwerekanwa imbere.',
    'Back to Sign In': 'Subira ku kwinjira',
    'Creating your account…': 'Turimo gufungura konti yawe…',
    'Welcome to Linka! 🎉': 'Urakaza neza kuri Linka! 🎉',
    'Check your email to confirm your account,': 'Reba imeyili yawe wemeze konti yawe,',
    'then sign in.': 'hanyuma winjire.',
    'Go to Sign In →': 'Jya kwinjira →',
    'Already have an account?': 'Usanzwe ufite konti?',
    'Active Users': 'Abakoresha',
    'Products Listed': 'Ibicuruzwa byashyizweho',
    'To Get Started': 'Kugirango utangire',
    'Explore quality products, properties, and trusted services all in one place.': 'Shaka ibicuruzwa byiza, amazu n’ibibanza, na serivisi zizewe ahantu hamwe.',
    'QUICK LINKS': 'AMAHUZA YIHUSE',
    'Quick links': 'Amahuza yihuse',
    'Share Post': 'Sangiza ubutumwa',
    'Share': 'Sangiza',
    'Followers': 'Abagukurikira',
    'Following': 'Urakurikira',
    'View Profile': 'Reba umwirondoro',
    'followers': 'abagukurikira',
    'This item is sold out': 'Iki gicuruzwa cyarangiye',
    'Your cart is empty': 'Agaseke kawe karimo ubusa',
    'Add products before placing an order.': 'Ongeramo ibicuruzwa mbere yo gutumiza.',
    'Notifications': 'Imenyesha',
    'No notifications yet': 'Nta menyesha afite',
    'Loading...': 'Birimo gutegurwa...',
    'Mark all read': 'Byose bisomwe',
    'Delete all': 'Siba byose',
    'Notification': 'Imenyesha',
    '← Back': '← Subira inyuma',
    'Orders': 'Ibyo watumije',
    'Seller': 'Umucuruzi',
    'Settings': 'Igenamiterere',
    'Edit Profile': 'Hindura umwirondoro',
    'Appearance': 'Imiterere',
    'Dark Mode': 'Uburyo bwijimye',
    'Currently:': 'Ubu: ',
    'Dark': 'Ibijimye',
    'Light': 'Icyerere',
    'Toggle Theme': 'Hindura uburyo',
    'Admin': 'Ubuyobozi',
    'Open Admin Panel': 'Fungura ubuyobozi',
    'Admin Panel': 'Inyandiko y’ubuyobozi',
    'Overview': 'Incamake',
    'Users': 'Abakoresha',
    'Products': 'Ibicuruzwa',
    'Seller Apps': 'Ubusabe bw’abacuruzi',
    'Seller Applications': 'Ubusabe bw’abacuruzi',
    'Promotions': 'Iyamamaza',
    'Ads': 'Amatangazo',
    'Reports': 'Raporo',
    'Platform health at a glance': 'Imiterere y’urubuga mu magambo make',
    'Recent Users': 'Abakoresha ba vuba',
    'Latest accounts on Linka': 'Konti nshya kuri Linka',
    'Manage platform users and roles': 'Cunga abakoresha n’uruhare rwabo',
    'All marketplace listings': 'Amatangazo yose y’isoko',
    'Review and approve users who want to become sellers': 'Suzuma kandi wemeze abakoresha bashaka kuba abacuruzi',
    'Promotion Requests': 'Ubusabe bwo kwamamaza',
    'Review promotion requests': 'Suzuma ubusabe bwo kwamamaza',
    'Advertisements': 'Amatangazo',
    'Manage site advertisements': 'Cunga amatangazo y’urubuga',
    'Role': 'Uruhare',
    'Seller': 'Umucuruzi',
    'Become a Seller': 'Ba umucuruzi',
    'List your products on Linka, manage orders and grow your business. Submit an application and our admin will review it.': 'Shyiraho ibicuruzwa byawe kuri Linka, cunga ibyatumijwe maze ugere imbere mu bucuruzi. Ohereza ubusabe, ubuyobozi burabusuzuma.',
    'Apply to Become Seller': 'Saba kuba umucuruzi',
    'Continue with Google': 'Komeza na Google',
    'By continuing you agree to Linka\'s Terms & Privacy Policy.': 'Ukomeje wemera Amabwiriza n’Politiki y’Ibanga ya Linka.',
    'Full Name': 'Amazina yose',
    'Phone (WhatsApp)': 'Telefoni (WhatsApp)',
    'Seller Account Pricing': 'Igiciro cya konti y’umucuruzi',
    'WhatsApp Number *': 'Nimero ya WhatsApp *',
    'Change photo': 'Hindura ifoto',
    'Seller Photos': 'Amafoto y’umucuruzi',
    'No posts yet': 'Nta butumwa burabaho',
    'Share something from the feed!': 'Sangiza abandi ikintu ku rubuga!',
    'New Follower': 'Umukurikira Mushya',
    'started following you': 'yatangiye kugukurikirana',
    'No contact provided': 'Nta nzira yo kuvugana yatanzwe',
    'Back to Sign In': 'Subira ku kwinjira',
    'Sign up with Google': 'Iyandikishe na Google',
    'Place Orders': 'Tanga utumiza',
    'This item is sold out': 'Iki gicuruzwa cyarangiye',
    'Seller': 'Umucuruzi',
    'Seller Applications': 'Ubusabe bw’abacuruzi',
    'Admin Panel': 'Inyandiko y’ubuyobozi',
    'Search': 'Shakisha',
    'Search products...': 'Shakisha ibicuruzwa...',
    'Search properties...': 'Shakisha amazu n\'ibibanza...',
    'Search services...': 'Shakisha serivisi...',
    'Create Post': 'Sangiza abandi',
    'Share something with the community...': 'Sangiza abaturage amakuru...',
    'Photo / Video': 'Ifoto / Video',
    'Publish Post': 'Sangiza',
    'Explore Linka': 'Menya Linka',
    'Explore Linka in Rwanda': 'Menya Linka mu Rwanda',
    'About Us': 'Abo turibo',
    'Contact Us': 'Twandikire',
    'Privacy Policy': 'Politiki y\'ibanga',
    'Terms of Service': 'Amabwiriza yo gukoresha',
    'Messages': 'Ubutumwa',
    'My Products': 'Ibicuruzwa byanjye',
    'My Orders': 'Ibyo natumije',
    'Account': 'Konti',
    'Promoted': 'Byamamazwe',
    'Featured Sellers': 'Abacuruzi batoranyijwe',
    'Trending Products': 'Ibicuruzwa bikunzwe',
    'Your marketplace to shop, sell & connect': 'Isoko ryawe ryo kugura, kugurisha no guhura n\'abandi',
    'Explore quality products, properties, and trusted services—all in one place.': 'Shaka ibicuruzwa byiza, amazu n\'ibibanza, na serivisi zizewe ahantu hamwe.',
    'Shop local products': 'Gura ibicuruzwa byo hafi',
    'Find property': 'Shaka inzu cyangwa ikibanza',
    'Browse services': 'Reba serivisi',
    'Read the Linka guide': 'Soma amabwiriza ya Linka',
    'How to use Linka': 'Uko wakoresha Linka',
    'Linka guide': 'Amabwiriza ya Linka',
    'contact the Linka team': 'vugana n\'itsinda rya Linka',
    'Buying guides': 'Amabwiriza yo kugura',
    'Discover Linka': 'Menya Linka',
    'Links': 'Amahuza',
    'Market': 'Isoko',
    'Housing': 'Amazu',
    'Open or close quick links': 'Fungura cyangwa ufunge amahuza yihuse',
    'Main navigation': 'Ibice by\'ingenzi',
    'Explore Linka sections': 'Menya ibice bya Linka',
    'Linka brings local product listings, property listings, service providers, and community posts together. Browse each section to compare available options, read the listing details, and contact the person who posted it. Linka helps people connect; buyers and sellers should confirm details and agree on transactions directly.': 'Linka ihuriza hamwe amatangazo y’ibicuruzwa, amazu n’ibibanza, serivisi n’ibyo abaturage basangiza abandi. Reba buri gice ugereranye ibyo ushobora guhitamo, usome ibisobanuro by’itangazo kandi uvugane n’uwaryanditse. Linka ihuza abantu; abaguzi n’abagurisha bagomba kugenzura amakuru no kumvikana ku igurisha ubwabo.',
    'Categories': 'Ibyiciro',
    'Cart': 'Agaseke',
    '+ Sell': '+ Gurisha',
    'All Categories': 'Ibyiciro byose',
    'Any Price': 'Igiciro icyo ari cyo cyose',
    'Apply Filters': 'Koresha utuyunguruzo',
    'Clear All': 'Kuraho byose',
    'All Products': 'Ibicuruzwa byose',
    'Become a Seller': 'Ba umucuruzi',
    'Seller Plans': 'Gahunda z\'abacuruzi',
    'Search products': 'Shakisha ibicuruzwa',
    'Filter by category': 'Yungurura ukurikije icyiciro',
    'Filter by price range': 'Yungurura ukurikije igiciro',
    'All Items': 'Ibicuruzwa byose',
    'Under 10,000 RWF': 'Munsi ya 10,000 RWF',
    '10,000–50,000 RWF': '10,000–50,000 RWF',
    '50,000–250,000 RWF': '50,000–250,000 RWF',
    '250,000–1M RWF': '250,000–1M RWF',
    '1M–5M RWF': '1M–5M RWF',
    '5M+ RWF': 'Hejuru ya 5M RWF',
    'Discover products from local sellers in Rwanda. Compare listings, check prices, and contact sellers directly.': 'Shaka ibicuruzwa by’abacuruzi bo mu Rwanda. Gereranya amatangazo, igenzure igiciro, hanyuma uvugane n’ugurisha.',
    'Property Type': 'Ubwoko bw\'umutungo',
    'For Rent': 'Birakodeshwa',
    'For Sale': 'Biragurishwa',
    'Land': 'Ikibanza',
    'Location & Price': 'Aho biherereye n\'igiciro',
    'Any location': 'Ahantu aho ari ho hose',
    'Price Range': 'Urugero rw\'ibiciro',
    '+ List Property': '+ Shyiraho inzu cyangwa ikibanza',
    'Browse houses, rentals, properties for sale, and land listings from listers in Rwanda. Use the location and price filters to find options, then review the description, photos, and contact details. Contact the lister to confirm availability, ownership or authority to rent or sell, viewing arrangements, and all costs before making a decision.': 'Reba amatangazo y’amazu, ayo gukodesha, ibigurishwa n’ibibanza byo mu Rwanda. Koresha utuyunguruzo tw’aho biherereye n’igiciro, hanyuma usome ibisobanuro, urebe amafoto n’amakuru yo kuvugana n’uwashyizeho itangazo. Mbere yo gufata icyemezo, wemeze ko bikiboneka, nyirabyo cyangwa uburenganzira bwo kubikodesha/kubigurisha, uko uzabisura n’amafaranga yose.',
    'Explore houses, rentals, properties for sale, and land across Rwanda. Filter by location and price, view photos and details, and contact listers directly to confirm availability, ownership, viewing arrangements, and costs before making a decision.': 'Reba amazu, aya gukodesha, ibigurishwa n’ibibanza byo mu Rwanda. Koresha utuyunguruzo tw’aho biherereye n’igiciro, urebe amafoto n’ibisobanuro, hanyuma uvugane n’uwashyizeho itangazo wemeze ko bikiboneka, nyirabyo, igihe cyo kubisura n’amafaranga yose mbere yo gufata icyemezo.',
    'Property type': 'Ubwoko bw’umutungo',
    'Property listings': 'Amatangazo y’amazu n’ibibanza',
    'Filter by location': 'Yungurura ukurikije aho biherereye',
    'Filter by property type': 'Yungurura ukurikije ubwoko bw’umutungo',
    'Location': 'Aho biherereye',
    'Location *': 'Aho biherereye *',
    'All Properties': 'Amazu n\'ibibanza byose',
    'Select a property': 'Hitamo inzu cyangwa ikibanza',
    'Property details will appear here.': 'Ibisobanuro by\'umutungo bizagaragara hano.',
    'No listings yet': 'Nta matangazo arahari',
    'No description provided.': 'Nta bisobanuro byatanzwe.',
    'Property Owner': 'Nyiri umutungo',
    'Property Lister': 'Uwashyizeho itangazo',
    'Location not specified': 'Aho biherereye ntiherekanwa',
    'Delete property': 'Siba itangazo ry’umutungo',
    'Edit property': 'Hindura itangazo ry’umutungo',
    'Property photos': 'Amafoto y’umutungo',
    'Show photo': 'Erekana ifoto',
    'Read more': 'Soma byinshi',
    'Read less': 'Hagarika',
    'Contact': 'Vugana',
    'No contact provided': 'Nta nzira yo kuvugana yatanzwe',
    'Edit': 'Hindura',
    'Delete': 'Siba',
    'beds': 'ibyumba',
    'baths': 'ubwiherero',
    'area': 'ubuso',
    'Bedrooms': 'Ibyumba byo kuryamamo',
    'Bathrooms': 'Ubwiherero',
    'Search properties by location or title': 'Shakisha inzu n\'ibibanza ukurikije aho biri cyangwa umutwe wabyo',
    'Search location, title...': 'Shakisha ahantu cyangwa umutwe...',
    'Sort properties': 'Tondeka amazu n\'ibibanza',
    'Price Low to High': 'Igiciro gitoya ujya ku kinini',
    'Price High to Low': 'Igiciro kinini ujya ku gitoya',
    'Search services': 'Shakisha serivisi',
    'Find trusted local professionals and services in Rwanda.': 'Shaka abanyamwuga na serivisi zizewe zo mu Rwanda.',
    '+ Offer a Service': '+ Tanga serivisi',
    'Book this Room': 'Teganya iki cyumba',
    'Your Full Name *': 'Amazina yawe yose *',
    'Your WhatsApp Number *': 'Nimero ya WhatsApp yawe *',
    'Check-in Date *': 'Itariki yo kwinjiramo *',
    'Check-out Date *': 'Itariki yo gusohokamo *',
    'Contact': 'Twandikire',
    'Terms': 'Amabwiriza',
    'Privacy': 'Ibanga',
    'English': 'Icyongereza',
    'Kinyarwanda': 'Ikinyarwanda',
    'French': 'Igifaransa',
    'Choose language': 'Hitamo ururimi',
    'Select language': 'Hitamo ururimi',
    'Loading...': 'Birimo gutegurwa...',
    'Loading': 'Birimo gutegurwa',
    'Apply filters': 'Koresha utuyunguruzo',
    'Clear filters': 'Kuraho utuyunguruzo',
    'Category': 'Icyiciro',
    'All categories': 'Ibyiciro byose',
    'Location': 'Aho biherereye',
    'Price': 'Igiciro',
    'Price range': 'Urugero rw\'ibiciro',
    'Sort by': 'Tondeka ukurikije',
    'Newest': 'Bishya',
    'Popular': 'Bikunzwe',
    'Filter': 'Yungurura',
    'View Details': 'Reba ibisobanuro',
    'Contact Seller': 'Vugana n\'ugurisha',
    'No results found': 'Nta byabonetse',
    'No listings found': 'Nta matangazo abonetse',
    'Add Listing': 'Shyiraho itangazo',
    'Create Listing': 'Kora itangazo',
    'Edit': 'Hindura',
    'Save': 'Bika',
    'Cancel': 'Reka',
    'Delete': 'Siba',
    'Close': 'Funga',
    'Name': 'Izina',
    'Email': 'Imeyili',
    'Password': 'Ijambo ry\'ibanga',
    'Phone': 'Telefoni',
    'Description': 'Ibisobanuro',
    'Address': 'Aderesi',
    'Required': 'Birakenewe',
    'Optional': 'Si itegeko',
    'Send Message': 'Ohereza ubutumwa',
    'Send': 'Ohereza',
    'Submit': 'Ohereza',
    'Message': 'Ubutumwa',
    'Share': 'Sangiza',
    'Like': 'Kunda',
    'Comment': 'Igitekerezo',
    'Reply': 'Subiza',
    'Follow': 'Kurikirana',
    'Following': 'Urakurikira',
    'Followers': 'Abagukurikira',
    'Posts': 'Ibyo washyizeho',
    'Products': 'Ibicuruzwa',
    'Property': 'Inzu n\'ikibanza',
    'Title': 'Umutwe',
    'Status': 'Imiterere',
    'Available': 'Birahari',
    'Sold': 'Byagurishijwe',
    'Rent': 'Gukodesha',
    'Buy': 'Kugura',
    'For Sale': 'Biragurishwa',
    'For Rent': 'Birakodeshwa',
    'Bedrooms': 'Ibyumba byo kuryamamo',
    'Bathrooms': 'Ubwiherero',
    'How to use Linka to find and share local opportunities': 'Uko wakoresha Linka ushaka kandi usangiza abandi amahirwe yo hafi',
    'Linka brings together product listings, property listings, local services, and community posts. This guide explains how to explore those sections and what to check before you contact a seller or make an agreement.': 'Linka ihuriza hamwe amatangazo y’ibicuruzwa, amazu n’ibibanza, serivisi zo hafi n’ibiganiro by’abaturage. Aya mabwiriza asobanura uko wabishakisha n’ibyo wagenzura mbere yo kuvugana n’ugurisha cyangwa kugira ibyo mwumvikanaho.',
    'Find the right section': 'Hitamo igice gikwiye',
    'Start in the section that matches what you need. The': 'Tangirira mu gice gihuye n’icyo ushaka. ',
    'is for products offered by sellers.': ' ni aho abacuruzi bashyira ibicuruzwa.',
    'contains houses, land, and rental listings.': ' harimo amatangazo y’amazu, ibibanza n’ayo gukodesha.',
    'helps you browse providers and their offers. The home feed is for community posts and updates.': ' hagufasha kubona abatanga serivisi n’ibyo batanga. Ahabanza hagaragaraho ibyo abaturage basangiza abandi n’amakuru mashya.',
    'Use the available search, category, location, and price filters to reduce a long list to relevant options. A filter only narrows the listings shown; it does not verify a seller, property, product, or service.': 'Koresha ubushakashatsi n’utuyunguruzo tw’icyiciro, ahantu n’igiciro kugira ngo ubone amahitamo akureba. Akayunguruzo kagabanya amatangazo ubonye gusa; ntikagenzura umucuruzi, inzu, ikibanza, igicuruzwa cyangwa serivisi.',
    'Review a listing before making a decision': 'Banza usuzume itangazo mbere yo gufata icyemezo',
    'Read the full description and compare it with the photos, price, location, and other details. If important information is missing or unclear, ask the lister before agreeing to anything.': 'Soma ibisobanuro byose, ubigereranye n’amafoto, igiciro, aho biherereye n’andi makuru. Niba hari amakuru y’ingenzi abura cyangwa atumvikana, baza uwashyizeho itangazo mbere yo kugira icyo mwumvikanaho.',
    'For a product, confirm its condition, what is included, the final price, and how delivery or collection will work. Ask for current photos or a demonstration where appropriate.': 'Ku gicuruzwa, banza umenye uko kimeze, ibikirimo, igiciro cya nyuma n’uko kizakugeraho cyangwa aho uzagitorera. Biba bikwiye, saba amafoto agezweho cyangwa ko bakwereka uko gikora.',
    'For a property, arrange a viewing and independently confirm that the person you meet has authority to rent or sell it. Ask about the total costs, terms, and required documents before paying.': 'Ku nzu cyangwa ikibanza, teganya kujya kubireba kandi wigenzurire ko umuntu uhuye na we yemerewe kubikodesha cyangwa kubigurisha. Baza ikiguzi cyose, amasezerano n’inyandiko zisabwa mbere yo kwishyura.',
    'For a service, agree in advance on the work to be done, timing, location, price, and any materials or extra costs.': 'Kuri serivisi, mwumvikane mbere ku kazi kazakorwa, igihe, aho kazakorerwa, igiciro n’ibikoresho cyangwa ibindi bishobora kwishyurwa.',
    'Use the listing\'s contact option to speak with its owner and keep a clear record of what you agree. Be cautious if someone pressures you to send money immediately, refuses reasonable questions, or asks for passwords, verification codes, or payment details.': 'Koresha uburyo bwo kuvugana n’uwashyizeho itangazo kandi ubike neza ibyo mwumvikanyeho. Witondere uguhatira kohereza amafaranga ako kanya, utanga ibisubizo bidashimishije ku bibazo bisanzwe, cyangwa ugusaba ijambo ry’ibanga, kode yo kwemeza konti cyangwa amakuru yo kwishyura.',
    'Buy and meet with care': 'Gura kandi muhure mwitondeye',
    'Linka connects people but is not a party to transactions between users and does not guarantee that a listing is accurate or that a transaction will be completed. Whenever possible, inspect a product or property before paying, meet in a suitable public place, and use a payment method you understand. Do not send money because a message claims that Linka will hold or release it unless you can verify that service through Linka\'s official channels.': 'Linka ihuza abantu ariko ntiyitabira amasezerano bagirana kandi ntiyemeza ko itangazo ari ukuri cyangwa ko igurisha rizagerwaho. Igihe bishoboka, banza urebe igicuruzwa cyangwa inzu mbere yo kwishyura, muhure ahantu rusange hatekanye kandi ukoreshe uburyo bwo kwishyura usobanukiwe. Ntukohereze amafaranga kubera ubutumwa buvuga ko Linka izayabika cyangwa izayarekura, keretse ubyemeje ukoresheje inzira zemewe za Linka.',
    'Never share your Linka password or one-time security codes. If a listing appears fraudulent, misleading, or unsafe, stop the conversation and': 'Ntuzigere usangiza abandi ijambo ry’ibanga rya Linka cyangwa kode z’umutekano zikoreshwa rimwe. Niba itangazo risa n’iry’uburiganya, riyobya cyangwa riteje impungenge, hagarika ibiganiro maze ',
    'with the listing details.': ' ubamenyeshe amakuru y’itangazo.',
    'Post a useful listing': 'Shyiraho itangazo rifasha abandi',
    'Sellers and providers can apply for an account and publish listings in the relevant section. Write an accurate title, explain the important details in complete sentences, set a clear price, identify the location, and upload photos you have the right to use. For property, include relevant features such as rooms, land or floor area, and rental or sale terms when applicable. For services, describe the work offered and any limits or additional charges.': 'Abacuruzi n’abatanga serivisi bashobora gusaba konti bagashyira amatangazo mu gice kibareba. Andika umutwe w’ukuri, usobanure amakuru y’ingenzi mu nteruro zuzuye, shyiraho igiciro gisobanutse n’aho igicuruzwa kiri, kandi ukoreshe amafoto wemerewe gukoresha. Ku nzu n’ibibanza, shyiramo amakuru afasha nk’ibyumba, ubuso n’amasezerano yo gukodesha cyangwa kugurisha. Kuri serivisi, sobanura akazi utanga, imbibi zako n’amafaranga y’inyongera ashobora kubaho.',
    'Keep contact details current and reply honestly to questions. Update or remove a listing when it is no longer available. Review Linka\'s': 'Komeza amakuru yo kukugeraho agezweho kandi usubize ibibazo ubikuye ku mutima. Vugurura cyangwa ukureho itangazo igihe ibicuruzwa bitakiboneka. Soma ',
    'and': ' na ',
    'before using the platform.': ' mbere yo gukoresha urubuga.',
    'Explore Linka': 'Menya Linka',
    'Browse the': 'Reba ',
    ', search': ', shaka ',
    ', discover': ', menya ',
    ', or learn': ', cyangwa umenye ',
    'properties': 'amazu n’ibibanza',
    'services': 'serivisi',
    'about Linka': 'ibyerekeye Linka',
  },
  fr: {
    'Home': 'Accueil',
    'Feed': 'Fil',
    'Marketplace': 'Marché',
    'Real Estate': 'Immobilier',
    'Services': 'Services',
    'Chat': 'Messages',
    'Profile': 'Profil',
    'My profile': 'Mon profil',
    'Sign Out': 'Se déconnecter',
    'Sign in': 'Se connecter',
    'Sign In': 'Se connecter',
    'Get Started': 'Commencer',
    'Sign up with Google': 'S’inscrire avec Google',
    'Continue with Google': 'Continuer avec Google',
    'By continuing you agree to Linka\'s Terms & Privacy Policy.': 'En continuant, vous acceptez les conditions et la politique de confidentialité de Linka.',
    'Full Name': 'Nom complet',
    'Your full name': 'Votre nom complet',
    'Username': 'Nom d’utilisateur',
    'Bio': 'Biographie',
    'Tell people about yourself...': 'Présentez-vous aux autres...',
    'Phone (WhatsApp)': 'Téléphone (WhatsApp)',
    'Change photo': 'Changer la photo',
    'Save Changes': 'Enregistrer les modifications',
    'Loading': 'Chargement',
    'Apply to Become a Seller': 'Demander à devenir vendeur',
    'Seller Account Pricing': 'Tarifs du compte vendeur',
    'WhatsApp Number *': 'Numéro WhatsApp *',
    'one-time': 'unique',
    'RWF/month': 'RWF/mois',
    'After 15 days you\'ll be asked to pay to continue. Trial accounts cannot access promoted listings.': 'Après 15 jours, vous devrez payer pour continuer. Les comptes d’essai ne peuvent pas utiliser les annonces sponsorisées.',
    'Setup fee:': 'Frais d’installation :',
    'Monthly:': 'Mensuel :',
    'Free trial:': 'Essai gratuit :',
    '15 days (no charge)': '15 jours (sans frais)',
    'Payment via MTN MoMo / Airtel Money to admin account shown after approval.': 'Paiement via MTN MoMo / Airtel Money sur le compte administrateur indiqué après approbation.',
    'Business Name *': 'Nom de l’entreprise *',
    'Your shop or business name': 'Nom de votre magasin ou entreprise',
    'Business Type *': 'Type d’entreprise *',
    'Select type': 'Choisir le type',
    'Food & Beverages': 'Alimentation et boissons',
    'Tell us about your business': 'Parlez-nous de votre activité',
    'What do you sell? How long have you been in business?': 'Que vendez-vous ? Depuis combien de temps exercez-vous ?',
    'Start Option *': 'Option de démarrage *',
    'Start with 15-day FREE trial': 'Commencer avec l’essai gratuit de 15 jours',
    'After 15 days you\'ll be asked to pay to continue. Trial accounts cannot access promoted listings.': 'Après 15 jours, vous devrez payer pour continuer. Les comptes d’essai ne peuvent pas utiliser les annonces sponsorisées.',
    'Start as Verified Seller (Paid)': 'Commencer comme vendeur vérifié (payant)',
    'Back to Sign In': 'Retour à la connexion',
    'Creating your account…': 'Création de votre compte…',
    'Welcome to Linka! 🎉': 'Bienvenue sur Linka ! 🎉',
    'Check your email to confirm your account,': 'Consultez vos e-mails pour confirmer votre compte,',
    'then sign in.': 'puis connectez-vous.',
    'Go to Sign In →': 'Aller à la connexion →',
    'Already have an account?': 'Vous avez déjà un compte ?',
    'Active Users': 'Utilisateurs actifs',
    'Products Listed': 'Produits publiés',
    'To Get Started': 'Pour commencer',
    'Explore quality products, properties, and trusted services all in one place.': 'Découvrez des produits de qualité, des biens immobiliers et des services fiables au même endroit.',
    'QUICK LINKS': 'LIENS RAPIDES',
    'Quick links': 'Liens rapides',
    'Share Post': 'Partager la publication',
    'Share': 'Partager',
    'Followers': 'Abonnés',
    'Following': 'Abonnements',
    'View Profile': 'Voir le profil',
    'followers': 'abonnés',
    'This item is sold out': 'Cet article est épuisé',
    'Your cart is empty': 'Votre panier est vide',
    'Add products before placing an order.': 'Ajoutez des produits avant de passer une commande.',
    'Notifications': 'Notifications',
    'No notifications yet': 'Aucune notification',
    'Loading...': 'Chargement...',
    'Mark all read': 'Tout marquer comme lu',
    'Delete all': 'Tout supprimer',
    'Notification': 'Notification',
    '← Back': '← Retour',
    'Orders': 'Commandes',
    'Seller': 'Vendeur',
    'Settings': 'Paramètres',
    'Edit Profile': 'Modifier le profil',
    'Appearance': 'Apparence',
    'Dark Mode': 'Mode sombre',
    'Currently:': 'Actuellement : ',
    'Dark': 'Sombre',
    'Light': 'Clair',
    'Toggle Theme': 'Changer le thème',
    'Admin': 'Administration',
    'Open Admin Panel': 'Ouvrir le panneau',
    'Admin Panel': 'Panneau d’administration',
    'Overview': 'Vue d’ensemble',
    'Users': 'Utilisateurs',
    'Products': 'Produits',
    'Seller Apps': 'Demandes vendeurs',
    'Seller Applications': 'Demandes vendeurs',
    'New Follower': 'Nouvel abonné',
    'started following you': 'commence à vous suivre',
    'Place Orders': 'Passer les commandes',
    'Promotions': 'Promotions',
    'Ads': 'Publicités',
    'Reports': 'Rapports',
    'Platform health at a glance': 'Vue rapide de l’état de la plateforme',
    'Recent Users': 'Utilisateurs récents',
    'Latest accounts on Linka': 'Derniers comptes sur Linka',
    'Manage platform users and roles': 'Gérer les utilisateurs et leurs rôles',
    'All marketplace listings': 'Toutes les annonces du marché',
    'Review and approve users who want to become sellers': 'Examiner et approuver les utilisateurs souhaitant devenir vendeurs',
    'Promotion Requests': 'Demandes de promotion',
    'Review promotion requests': 'Examiner les demandes de promotion',
    'Advertisements': 'Publicités',
    'Manage site advertisements': 'Gérer les publicités du site',
    'Role': 'Rôle',
    'Become a Seller': 'Devenir vendeur',
    'List your products on Linka, manage orders and grow your business. Submit an application and our admin will review it.': 'Publiez vos produits sur Linka, gérez vos commandes et développez votre activité. Envoyez une demande que notre équipe examinera.',
    'Apply to Become Seller': 'Demander à devenir vendeur',
    'Full Name': 'Nom complet',
    'Phone (WhatsApp)': 'Téléphone (WhatsApp)',
    'Seller Account Pricing': 'Tarifs du compte vendeur',
    'WhatsApp Number *': 'Numéro WhatsApp *',
    'Change photo': 'Changer la photo',
    'Seller Photos': 'Photos du vendeur',
    'No posts yet': 'Aucune publication',
    'Share something from the feed!': 'Partagez quelque chose depuis le fil !',
    'Search': 'Rechercher',
    'Search products...': 'Rechercher des produits...',
    'Search properties...': 'Rechercher des biens immobiliers...',
    'Search services...': 'Rechercher des services...',
    'Create Post': 'Créer une publication',
    'Share something with the community...': 'Partagez quelque chose avec la communauté...',
    'Photo / Video': 'Photo / Vidéo',
    'Publish Post': 'Publier',
    'Explore Linka': 'Découvrir Linka',
    'Explore Linka in Rwanda': 'Découvrir Linka au Rwanda',
    'About Us': 'À propos',
    'Contact Us': 'Nous contacter',
    'Privacy Policy': 'Politique de confidentialité',
    'Terms of Service': 'Conditions d’utilisation',
    'Messages': 'Messages',
    'My Products': 'Mes produits',
    'My Orders': 'Mes commandes',
    'Account': 'Compte',
    'Promoted': 'Sponsorisé',
    'Featured Sellers': 'Vendeurs à la une',
    'Trending Products': 'Produits tendance',
    'Your marketplace to shop, sell & connect': 'Votre marché pour acheter, vendre et échanger',
    'Explore quality products, properties, and trusted services—all in one place.': 'Découvrez des produits de qualité, des biens immobiliers et des services fiables au même endroit.',
    'Shop local products': 'Acheter local',
    'Find property': 'Trouver un bien immobilier',
    'Browse services': 'Parcourir les services',
    'Read the Linka guide': 'Lire le guide Linka',
    'How to use Linka': 'Comment utiliser Linka',
    'Linka guide': 'Guide Linka',
    'contact the Linka team': 'contacter l’équipe Linka',
    'Buying guides': 'Guides d’achat',
    'Discover Linka': 'Découvrir Linka',
    'Links': 'Liens',
    'Market': 'Marché',
    'Housing': 'Logement',
    'Open or close quick links': 'Ouvrir ou fermer les liens rapides',
    'Main navigation': 'Navigation principale',
    'Explore Linka sections': 'Découvrir les rubriques Linka',
    'Linka brings local product listings, property listings, service providers, and community posts together. Browse each section to compare available options, read the listing details, and contact the person who posted it. Linka helps people connect; buyers and sellers should confirm details and agree on transactions directly.': 'Linka rassemble des annonces de produits, de biens immobiliers, de prestataires de services et des publications communautaires. Parcourez les rubriques pour comparer les offres, lire les détails et contacter leur auteur. Linka met les personnes en relation ; acheteurs et vendeurs doivent vérifier les informations et conclure leurs transactions directement.',
    'Categories': 'Catégories',
    'Cart': 'Panier',
    '+ Sell': '+ Vendre',
    'All Categories': 'Toutes les catégories',
    'Any Price': 'Tous les prix',
    'Apply Filters': 'Appliquer les filtres',
    'Clear All': 'Tout effacer',
    'All Products': 'Tous les produits',
    'Become a Seller': 'Devenir vendeur',
    'Seller Plans': 'Offres vendeur',
    'Search products': 'Rechercher des produits',
    'Filter by category': 'Filtrer par catégorie',
    'Filter by price range': 'Filtrer par fourchette de prix',
    'All Items': 'Tous les articles',
    'Under 10,000 RWF': 'Moins de 10 000 RWF',
    '10,000–50,000 RWF': '10 000–50 000 RWF',
    '50,000–250,000 RWF': '50 000–250 000 RWF',
    '250,000–1M RWF': '250 000–1 M RWF',
    '1M–5M RWF': '1 M–5 M RWF',
    '5M+ RWF': 'Plus de 5 M RWF',
    'Discover products from local sellers in Rwanda. Compare listings, check prices, and contact sellers directly.': 'Découvrez les produits de vendeurs locaux au Rwanda. Comparez les annonces, vérifiez les prix et contactez les vendeurs directement.',
    'Property Type': 'Type de bien',
    'All Properties': 'Tous les biens',
    'For Rent': 'À louer',
    'For Sale': 'À vendre',
    'Land': 'Terrain',
    'Location & Price': 'Emplacement et prix',
    'Any location': 'Tous les lieux',
    'Price Range': 'Fourchette de prix',
    '+ List Property': '+ Publier un bien',
    'Browse houses, rentals, properties for sale, and land listings from listers in Rwanda. Use the location and price filters to find options, then review the description, photos, and contact details. Contact the lister to confirm availability, ownership or authority to rent or sell, viewing arrangements, and all costs before making a decision.': 'Parcourez les annonces de maisons, locations, biens à vendre et terrains au Rwanda. Filtrez par lieu et prix, puis consultez la description, les photos et les coordonnées. Avant de décider, confirmez la disponibilité, la propriété ou l’autorisation de louer ou vendre, les modalités de visite et tous les frais auprès de l’annonceur.',
    'Explore houses, rentals, properties for sale, and land across Rwanda. Filter by location and price, view photos and details, and contact listers directly to confirm availability, ownership, viewing arrangements, and costs before making a decision.': 'Découvrez les maisons, locations, biens à vendre et terrains au Rwanda. Filtrez par lieu et prix, consultez les photos et les détails, puis contactez directement les annonceurs pour confirmer la disponibilité, la propriété, les visites et tous les frais avant de décider.',
    'Property type': 'Type de bien',
    'Property listings': 'Annonces immobilières',
    'Filter by location': 'Filtrer par emplacement',
    'Filter by property type': 'Filtrer par type de bien',
    'Location': 'Emplacement',
    'Location *': 'Emplacement *',
    'Search properties by location or title': 'Rechercher un bien par lieu ou par titre',
    'Search location, title...': 'Rechercher un lieu ou un titre...',
    'Sort properties': 'Trier les biens',
    'Price Low to High': 'Prix croissant',
    'Price High to Low': 'Prix décroissant',
    'Select a property': 'Sélectionner un bien',
    'Property details will appear here.': 'Les détails du bien apparaîtront ici.',
    'No listings yet': 'Aucune annonce',
    'No description provided.': 'Aucune description fournie.',
    'Property Owner': 'Propriétaire',
    'Property Lister': 'Annonceur',
    'Location not specified': 'Emplacement non indiqué',
    'Delete property': 'Supprimer le bien',
    'Edit property': 'Modifier le bien',
    'Property photos': 'Photos du bien',
    'Show photo': 'Afficher la photo',
    'Read more': 'Lire plus',
    'Read less': 'Lire moins',
    'Contact': 'Contacter',
    'No contact provided': 'Aucun moyen de contact',
    'Edit': 'Modifier',
    'Delete': 'Supprimer',
    'beds': 'chambres',
    'baths': 'salles de bain',
    'area': 'superficie',
    'Bedrooms': 'Chambres',
    'Bathrooms': 'Salles de bain',
    'Find trusted local professionals and services in Rwanda.': 'Trouvez des professionnels locaux fiables et des services au Rwanda.',
    '+ Offer a Service': '+ Proposer un service',
    'Search services': 'Rechercher des services',
    'Book this Room': 'Réserver cette chambre',
    'Your Full Name *': 'Votre nom complet *',
    'Your WhatsApp Number *': 'Votre numéro WhatsApp *',
    'Check-in Date *': 'Date d’arrivée *',
    'Check-out Date *': 'Date de départ *',
    'Contact': 'Contact',
    'Terms': 'Conditions',
    'Privacy': 'Confidentialité',
    'English': 'Anglais',
    'Kinyarwanda': 'Kinyarwanda',
    'French': 'Français',
    'Choose language': 'Choisir la langue',
    'Select language': 'Choisir la langue',
    'Loading...': 'Chargement...',
    'Loading': 'Chargement',
    'Apply filters': 'Appliquer les filtres',
    'Clear filters': 'Effacer les filtres',
    'Category': 'Catégorie',
    'All categories': 'Toutes les catégories',
    'Location': 'Emplacement',
    'Price': 'Prix',
    'Price range': 'Fourchette de prix',
    'Sort by': 'Trier par',
    'Newest': 'Plus récents',
    'Popular': 'Populaires',
    'Filter': 'Filtrer',
    'View Details': 'Voir les détails',
    'Contact Seller': 'Contacter le vendeur',
    'No results found': 'Aucun résultat trouvé',
    'No listings found': 'Aucune annonce trouvée',
    'Add Listing': 'Ajouter une annonce',
    'Create Listing': 'Créer une annonce',
    'Edit': 'Modifier',
    'Save': 'Enregistrer',
    'Cancel': 'Annuler',
    'Delete': 'Supprimer',
    'Close': 'Fermer',
    'Name': 'Nom',
    'Email': 'E-mail',
    'Password': 'Mot de passe',
    'Phone': 'Téléphone',
    'Description': 'Description',
    'Address': 'Adresse',
    'Required': 'Obligatoire',
    'Optional': 'Facultatif',
    'Send Message': 'Envoyer le message',
    'Send': 'Envoyer',
    'Submit': 'Soumettre',
    'Message': 'Message',
    'Share': 'Partager',
    'Like': 'J’aime',
    'Comment': 'Commenter',
    'Reply': 'Répondre',
    'Follow': 'Suivre',
    'Following': 'Abonné',
    'Followers': 'Abonnés',
    'Posts': 'Publications',
    'Products': 'Produits',
    'Property': 'Bien immobilier',
    'Title': 'Titre',
    'Status': 'Statut',
    'Available': 'Disponible',
    'Sold': 'Vendu',
    'Rent': 'Location',
    'Buy': 'Acheter',
    'For Sale': 'À vendre',
    'For Rent': 'À louer',
    'Bedrooms': 'Chambres',
    'Bathrooms': 'Salles de bain',
    'How to use Linka to find and share local opportunities': 'Comment utiliser Linka pour trouver et partager des opportunités locales',
    'Linka brings together product listings, property listings, local services, and community posts. This guide explains how to explore those sections and what to check before you contact a seller or make an agreement.': 'Linka rassemble des annonces de produits, de biens immobiliers et de services locaux, ainsi que des publications communautaires. Ce guide explique comment parcourir ces rubriques et les points à vérifier avant de contacter un vendeur ou de conclure un accord.',
    'Find the right section': 'Choisir la bonne rubrique',
    'Start in the section that matches what you need. The': 'Commencez par la rubrique correspondant à votre recherche. ',
    'is for products offered by sellers.': ' regroupe les produits proposés par les vendeurs.',
    'contains houses, land, and rental listings.': ' présente des maisons, des terrains et des locations.',
    'helps you browse providers and their offers. The home feed is for community posts and updates.': ' vous permet de parcourir les offres de prestataires. Le fil d’accueil présente les publications et actualités de la communauté.',
    'Use the available search, category, location, and price filters to reduce a long list to relevant options. A filter only narrows the listings shown; it does not verify a seller, property, product, or service.': 'Utilisez la recherche et les filtres par catégorie, emplacement et prix pour trouver les annonces pertinentes. Un filtre réduit uniquement les résultats affichés ; il ne vérifie ni le vendeur, ni le bien, ni le produit, ni le service.',
    'Review a listing before making a decision': 'Examiner une annonce avant de décider',
    'Read the full description and compare it with the photos, price, location, and other details. If important information is missing or unclear, ask the lister before agreeing to anything.': 'Lisez toute la description et comparez-la aux photos, au prix, à l’emplacement et aux autres détails. Si une information importante manque ou n’est pas claire, demandez des précisions avant de conclure un accord.',
    'For a product, confirm its condition, what is included, the final price, and how delivery or collection will work. Ask for current photos or a demonstration where appropriate.': 'Pour un produit, vérifiez son état, ce qui est inclus, le prix final et les modalités de livraison ou de retrait. Demandez des photos récentes ou une démonstration si nécessaire.',
    'For a property, arrange a viewing and independently confirm that the person you meet has authority to rent or sell it. Ask about the total costs, terms, and required documents before paying.': 'Pour un bien immobilier, organisez une visite et vérifiez par vous-même que la personne rencontrée est autorisée à le louer ou à le vendre. Renseignez-vous sur le coût total, les conditions et les documents requis avant de payer.',
    'For a service, agree in advance on the work to be done, timing, location, price, and any materials or extra costs.': 'Pour un service, convenez à l’avance du travail à effectuer, du délai, du lieu, du prix et des éventuels matériaux ou frais supplémentaires.',
    'Use the listing\'s contact option to speak with its owner and keep a clear record of what you agree. Be cautious if someone pressures you to send money immediately, refuses reasonable questions, or asks for passwords, verification codes, or payment details.': 'Utilisez le moyen de contact de l’annonce pour parler à son auteur et conservez une trace claire de votre accord. Méfiez-vous des personnes qui vous pressent d’envoyer de l’argent, refusent des questions raisonnables ou demandent des mots de passe, des codes de vérification ou des coordonnées de paiement.',
    'Buy and meet with care': 'Acheter et se rencontrer en toute prudence',
    'Linka connects people but is not a party to transactions between users and does not guarantee that a listing is accurate or that a transaction will be completed. Whenever possible, inspect a product or property before paying, meet in a suitable public place, and use a payment method you understand. Do not send money because a message claims that Linka will hold or release it unless you can verify that service through Linka\'s official channels.': 'Linka met des personnes en relation, mais ne participe pas aux transactions entre utilisateurs et ne garantit ni l’exactitude d’une annonce ni la réalisation d’une transaction. Dans la mesure du possible, examinez le produit ou le bien avant de payer, rencontrez-vous dans un lieu public adapté et utilisez un moyen de paiement que vous comprenez. N’envoyez pas d’argent sur la foi d’un message affirmant que Linka le conservera ou le libérera, sauf si vous pouvez confirmer ce service par les canaux officiels de Linka.',
    'Never share your Linka password or one-time security codes. If a listing appears fraudulent, misleading, or unsafe, stop the conversation and': 'Ne partagez jamais votre mot de passe Linka ni vos codes de sécurité à usage unique. Si une annonce semble frauduleuse, trompeuse ou risquée, mettez fin à la conversation et ',
    'with the listing details.': ' en communiquant les détails de l’annonce.',
    'Post a useful listing': 'Publier une annonce utile',
    'Sellers and providers can apply for an account and publish listings in the relevant section. Write an accurate title, explain the important details in complete sentences, set a clear price, identify the location, and upload photos you have the right to use. For property, include relevant features such as rooms, land or floor area, and rental or sale terms when applicable. For services, describe the work offered and any limits or additional charges.': 'Les vendeurs et prestataires peuvent demander un compte et publier des annonces dans la rubrique correspondante. Choisissez un titre exact, décrivez les détails importants en phrases complètes, indiquez clairement le prix et le lieu, et ajoutez des photos que vous êtes autorisé à utiliser. Pour un bien immobilier, précisez notamment le nombre de pièces, la superficie et les conditions de location ou de vente. Pour un service, décrivez le travail proposé, ses limites et les frais supplémentaires éventuels.',
    'Keep contact details current and reply honestly to questions. Update or remove a listing when it is no longer available. Review Linka\'s': 'Gardez vos coordonnées à jour et répondez honnêtement aux questions. Modifiez ou retirez une annonce lorsqu’elle n’est plus disponible. Consultez les ',
    'and': ' et la ',
    'before using the platform.': ' avant d’utiliser la plateforme.',
    'Explore Linka': 'Découvrir Linka',
    'Browse the': 'Parcourez le ',
    ', search': ', recherchez des ',
    ', discover': ', découvrez les ',
    ', or learn': ', ou découvrez ',
    'properties': 'biens immobiliers',
    'services': 'services',
    'about Linka': 'Linka',
  },
};

Object.assign(translations.rw, buyingGuideTranslations.rw);
Object.assign(translations.fr, buyingGuideTranslations.fr);
Object.assign(translations.rw, catalogTranslations.rw);
Object.assign(translations.fr, catalogTranslations.fr);

const metadataTranslations = {
  rw: {
    'How to Use Linka | Buying and Selling Guide': 'Uko wakoresha Linka | Amabwiriza yo kugura no kugurisha',
    'A practical guide to browsing Linka, comparing local listings, contacting sellers, and making safer buying and selling decisions in Rwanda.': 'Amabwiriza yo gushakisha kuri Linka, kugereranya amatangazo yo hafi, kuvugana n’abacuruzi no gufata imyanzuro itekanye yo kugura no kugurisha mu Rwanda.',
    'About Us - Linka': 'Abo turibo - Linka',
    'Learn about Linka, a Rwanda-based platform connecting people with local products, properties, services, and community updates.': 'Menya ibyerekeye Linka, urubuga rwo mu Rwanda ruhuza abantu n’ibicuruzwa, amazu n’ibibanza, serivisi n’amakuru y’abaturage bo hafi.',
    'Admin — Linka': 'Ubuyobozi — Linka',
    'Chat': 'Ubutumwa',
    'Contact Us — Linka': 'Twandikire — Linka',
    'Contact Linka in Kigali, Rwanda, for help with accounts, seller applications, listings, payments, or technical support.': 'Vugana na Linka i Kigali mu Rwanda kugira ngo ugufashe kuri konti, ubusabe bw’abacuruzi, amatangazo, ubwishyu cyangwa ibibazo bya tekiniki.',
    'Reset Password': 'Hindura ijambo ry’ibanga',
    'Sign In — Linka': 'Injira — Linka',
    'Privacy Policy — Linka': 'Politiki y’ibanga — Linka',
    'Profile — Linka': 'Umwirondoro — Linka',
    'Seller Profile — Linka': 'Umwirondoro w’umucuruzi — Linka',
    'Set New Password': 'Shyiraho ijambo ry’ibanga rishya',
    'Terms of Service — Linka': 'Amabwiriza yo gukoresha — Linka',
    'Linka | Rwanda Marketplace, Homes & Services': 'Linka | Isoko ryo mu Rwanda, amazu na serivisi',
    'Marketplace in Rwanda | Shop Local on Linka': 'Isoko ryo mu Rwanda | Gura kuri Linka',
    'Browse products from local sellers in Rwanda. Search by category and price, compare listings, and contact sellers directly through Linka.': 'Reba ibicuruzwa by’abacuruzi bo mu Rwanda. Shakisha ukurikije icyiciro n’igiciro, gereranya amatangazo kandi uvugane n’abacuruzi kuri Linka.',
    'Houses, Land & Rentals in Rwanda | Linka Real Estate': 'Amazu, ibibanza n’ibikodeshwa mu Rwanda | Linka',
    'Explore homes, land and rental properties listed in Rwanda. Filter by location and price, review property details, and contact listers on Linka.': 'Shaka amazu, ibibanza n’imitungo ikodeshwa iri mu Rwanda. Yungurura ukurikije aho iherereye n’igiciro, usome ibisobanuro kandi uvugane n’uwashyizeho itangazo kuri Linka.',
    'Local Services in Rwanda | Linka': 'Serivisi zo mu Rwanda | Linka',
    'Find local professionals and services in Rwanda. Browse service listings, compare details, and contact providers directly through Linka.': 'Shaka abanyamwuga na serivisi zo mu Rwanda. Reba amatangazo ya serivisi, ugereranye ibisobanuro kandi uvugane n’abazitanze kuri Linka.',
    'Buying Guides for Rwanda | Linka': 'Amabwiriza yo kugura mu Rwanda | Linka',
    'Practical buying guides for Rwanda': 'Amabwiriza ngiro yo kugura mu Rwanda',
    'Practical buying guides to help you compare offers and shop more safely in Rwanda.': 'Amabwiriza agufasha kugereranya ibicuruzwa no kugura mu mutekano mu Rwanda.',
  },
  fr: {
    'How to Use Linka | Buying and Selling Guide': 'Comment utiliser Linka | Guide d’achat et de vente',
    'A practical guide to browsing Linka, comparing local listings, contacting sellers, and making safer buying and selling decisions in Rwanda.': 'Un guide pratique pour parcourir Linka, comparer les annonces locales, contacter les vendeurs et prendre des décisions d’achat et de vente plus sûres au Rwanda.',
    'About Us - Linka': 'À propos de Linka',
    'Learn about Linka, a Rwanda-based platform connecting people with local products, properties, services, and community updates.': 'Découvrez Linka, une plateforme basée au Rwanda qui met en relation les personnes autour des produits locaux, des biens immobiliers, des services et des actualités communautaires.',
    'Admin — Linka': 'Administration — Linka',
    'Chat': 'Messages',
    'Contact Us — Linka': 'Nous contacter — Linka',
    'Contact Linka in Kigali, Rwanda, for help with accounts, seller applications, listings, payments, or technical support.': 'Contactez Linka à Kigali, au Rwanda, pour obtenir de l’aide concernant les comptes, les demandes de vendeurs, les annonces, les paiements ou l’assistance technique.',
    'Reset Password': 'Réinitialiser le mot de passe',
    'Sign In — Linka': 'Connexion — Linka',
    'Privacy Policy — Linka': 'Politique de confidentialité — Linka',
    'Profile — Linka': 'Profil — Linka',
    'Seller Profile — Linka': 'Profil du vendeur — Linka',
    'Set New Password': 'Définir un nouveau mot de passe',
    'Terms of Service — Linka': 'Conditions d’utilisation — Linka',
    'Linka | Rwanda Marketplace, Homes & Services': 'Linka | Marché, logements et services au Rwanda',
    'Marketplace in Rwanda | Shop Local on Linka': 'Marché au Rwanda | Acheter local sur Linka',
    'Browse products from local sellers in Rwanda. Search by category and price, compare listings, and contact sellers directly through Linka.': 'Parcourez les produits de vendeurs locaux au Rwanda. Recherchez par catégorie et par prix, comparez les annonces et contactez directement les vendeurs sur Linka.',
    'Houses, Land & Rentals in Rwanda | Linka Real Estate': 'Maisons, terrains et locations au Rwanda | Immobilier Linka',
    'Explore homes, land and rental properties listed in Rwanda. Filter by location and price, review property details, and contact listers on Linka.': 'Découvrez les maisons, terrains et locations au Rwanda. Filtrez par lieu et par prix, consultez les détails et contactez les annonceurs sur Linka.',
    'Local Services in Rwanda | Linka': 'Services locaux au Rwanda | Linka',
    'Find local professionals and services in Rwanda. Browse service listings, compare details, and contact providers directly through Linka.': 'Trouvez des professionnels et des services locaux au Rwanda. Parcourez les annonces, comparez les détails et contactez directement les prestataires sur Linka.',
    'Buying Guides for Rwanda | Linka': 'Guides d’achat au Rwanda | Linka',
    'Practical buying guides for Rwanda': 'Guides pratiques pour acheter au Rwanda',
    'Practical buying guides to help you compare offers and shop more safely in Rwanda.': 'Des guides pratiques pour comparer les offres et acheter plus sûrement au Rwanda.',
  },
};

const localeCodes = ['en', 'rw', 'fr'];
const localeLabels = { en: 'English', rw: 'Kinyarwanda', fr: 'Français' };
const localePrefix = /^\/(rw|fr)(?=\/|$)/;
const pagePaths = new Set([
  '/', '/about', '/admin', '/buying-guides', '/chat', '/contact', '/forgot', '/how-to-use-linka',
  '/login', '/marketplace', '/privacy', '/profile', '/realestate',
  '/reset-password', '/seller-profile', '/services', '/terms',
]);
const originalText = new WeakMap();
const originalAttributes = new WeakMap();
const userContentSelector = [
  '#posts-feed', '#stories-row', '#messages-container', '#products-grid',
  '#services-grid', '#seller-products', '#seller-services', '#products-table',
  '.post-card', '.product-card', '.service-card', '.property-card',
  '.chat-message', '.message-item', '[data-user-content]',
].join(',');
let translating = false;

function getLocale() {
  const prefix = window.location.pathname.match(localePrefix);
  const queryLocale = new URLSearchParams(window.location.search).get('lang');
  return prefix ? prefix[1] : localeCodes.includes(queryLocale) ? queryLocale : 'en';
}

function basePath(pathname) {
  let path = pathname.replace(localePrefix, '') || '/';
  path = path.replace(/\.html$/i, '');
  if (path === '/index' || path === '') return '/';
  return path;
}

function translateTextNode(node, locale) {
  const current = originalText.has(node) ? originalText.get(node) : node.data;
  if (!originalText.has(node)) originalText.set(node, current);
  const match = current.match(/^(\s*)([\s\S]*?)(\s*)$/);
  const value = match[2];
  const translated = translations[locale]?.[value] || value;
  node.data = `${match[1]}${translated}${match[3]}`;
}

function translateElement(element, locale) {
  const walker = document.createTreeWalker(element, NodeFilter.SHOW_TEXT, {
    acceptNode(node) {
      if (!node.data.trim() || node.parentElement?.closest(`script,style,textarea,pre,code,[data-no-translate],${userContentSelector}`)) {
        return NodeFilter.FILTER_REJECT;
      }
      return NodeFilter.FILTER_ACCEPT;
    },
  });
  let node;
  while ((node = walker.nextNode())) translateTextNode(node, locale);
  const elements = [element, ...element.querySelectorAll('[placeholder],[title],[aria-label]')];
  for (const target of elements) {
    if (!(target instanceof Element) || target.closest(userContentSelector)) continue;
    let originals = originalAttributes.get(target);
    if (!originals) {
      originals = new Map();
      originalAttributes.set(target, originals);
    }
    for (const attribute of ['placeholder', 'title', 'aria-label', 'label']) {
      if (!target.hasAttribute(attribute)) continue;
      if (!originals.has(attribute)) originals.set(attribute, target.getAttribute(attribute));
      const source = originals.get(attribute);
      target.setAttribute(attribute, translations[locale]?.[source] || source);
    }
  }
}

function localizeLinks(locale) {
  document.querySelectorAll('a[href]').forEach((link) => {
    const href = link.getAttribute('href');
    if (!href || href.startsWith('#') || href.startsWith('mailto:') || href.startsWith('tel:')) return;
    const url = new URL(href, window.location.href);
    if (url.origin !== window.location.origin) return;
    let path = url.pathname;
    if (/\.html$/i.test(path)) path = path.replace(/\.html$/i, '');
    else if (/\.[a-z0-9]+$/i.test(path)) return;
    path = path.replace(localePrefix, '') || '/';
    if (path === '/index') path = '/';
    if (!pagePaths.has(path)) return;
    url.pathname = locale === 'en' ? path : `/${locale}${path.startsWith('/') ? path : `/${path}`}`;
    link.href = `${url.pathname}${url.search}${url.hash}`;
  });
}

function updateLocaleMetadata(locale) {
  document.documentElement.lang = locale;
  document.documentElement.setAttribute('translate', 'no');
  document.documentElement.classList.add('notranslate');
  const title = document.querySelector('title');
  if (title) {
    const originalTitle = title.dataset.i18nOriginal || title.textContent;
    title.dataset.i18nOriginal = originalTitle;
    title.textContent = metadataTranslations[locale]?.[originalTitle] || originalTitle;
  }
  const description = document.querySelector('meta[name="description"]');
  if (description) {
    const originalDescription = description.dataset.i18nOriginal || description.content;
    description.dataset.i18nOriginal = originalDescription;
    description.content = metadataTranslations[locale]?.[originalDescription] || originalDescription;
  }
  const canonical = document.querySelector('link[rel="canonical"]');
  const path = basePath(window.location.pathname);
  const cleanPath = path === '/index.html' ? '/' : path;
  if (canonical) canonical.href = `${window.location.origin}${locale === 'en' ? cleanPath : `/${locale}${cleanPath}`}`;
  for (const code of localeCodes) {
    let alternate = document.querySelector(`link[rel="alternate"][hreflang="${code}"]`);
    if (!alternate) {
      alternate = document.createElement('link');
      alternate.rel = 'alternate';
      alternate.hreflang = code;
      document.head.appendChild(alternate);
    }
    alternate.href = `${window.location.origin}${code === 'en' ? cleanPath : `/${code}${cleanPath}`}`;
  }
}

function ensureLanguagePicker(locale) {
  if (document.getElementById('linka-language-picker')) return;
  const host = document.querySelector('.nav-right') || document.querySelector('.navbar .container') || document.querySelector('.navbar') || document.body;
  const label = document.createElement('div');
  label.className = `linka-language-picker${host === document.body || host.matches?.('.navbar') || host.matches?.('.navbar .container') ? ' linka-language-picker-floating' : ''}`;
  label.innerHTML = `
    <button id="linka-language-picker" class="linka-language-picker-button" type="button" aria-label="${localeLabels[locale]}" aria-haspopup="menu" aria-expanded="false">
      <span class="linka-language-flag linka-language-flag-${locale}" aria-hidden="true"></span>
      <span class="linka-language-chevron" aria-hidden="true"></span>
    </button>
    <div class="linka-language-menu" role="menu" aria-label="Choose language">
      ${localeCodes.map((code) => `
        <button type="button" role="menuitem" class="linka-language-option" data-locale="${code}" aria-label="${localeLabels[code]}">
          <span class="linka-language-flag linka-language-flag-${code}" aria-hidden="true"></span>
          <span>${localeLabels[code]}</span>
        </button>`).join('')}
    </div>`;
  if (host.classList.contains('nav-right')) host.prepend(label);
  else host.append(label);
  const button = label.querySelector('#linka-language-picker');
  const menu = label.querySelector('.linka-language-menu');
  button.addEventListener('click', (event) => {
    event.stopPropagation();
    const open = menu.classList.toggle('is-open');
    button.setAttribute('aria-expanded', String(open));
  });
  menu.querySelectorAll('[data-locale]').forEach((option) => {
    option.addEventListener('click', () => {
      const nextLocale = option.dataset.locale;
      button.setAttribute('aria-label', localeLabels[nextLocale]);
      button.querySelector('.linka-language-flag').className = `linka-language-flag linka-language-flag-${nextLocale}`;
    const path = basePath(window.location.pathname);
    window.location.assign(`${nextLocale === 'en' ? path : `/${nextLocale}${path === '/' ? '/' : path}`}${window.location.search}${window.location.hash}`);
    });
  });
  document.addEventListener('click', (event) => {
    if (!label.contains(event.target)) {
      menu.classList.remove('is-open');
      button.setAttribute('aria-expanded', 'false');
    }
  });
}

function applyLocale(locale) {
  if (translating || !localeCodes.includes(locale)) return;
  translating = true;
  translateElement(document.body, locale);
  localizeLinks(locale);
  updateLocaleMetadata(locale);
  ensureLanguagePicker(locale);
  const picker = document.getElementById('linka-language-picker');
  if (picker) {
    picker.setAttribute('aria-label', translations[locale]?.['Choose language'] || 'Choose language');
    const flag = picker.querySelector('.linka-language-flag');
    if (flag) flag.className = `linka-language-flag linka-language-flag-${locale}`;
  }
  translating = false;
}

const initialLocale = getLocale();
const stylesheet = document.createElement('link');
stylesheet.rel = 'stylesheet';
stylesheet.href = '/src/css/i18n.css?v=20261226-notranslate';
document.head.appendChild(stylesheet);
applyLocale(initialLocale);

const observer = new MutationObserver((records) => {
  if (translating) return;
  const locale = getLocale();
  translating = true;
  for (const record of records) {
    record.addedNodes.forEach((node) => {
      if (node.nodeType === Node.TEXT_NODE && !node.parentElement?.closest(userContentSelector)) translateTextNode(node, locale);
      else if (node.nodeType === Node.ELEMENT_NODE) translateElement(node, locale);
    });
  }
  localizeLinks(locale);
  ensureLanguagePicker(locale);
  translating = false;
});
observer.observe(document.body, { childList: true, subtree: true });
