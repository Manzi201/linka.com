// ═══════════════════════════════════════════════════════════════
// Linka — Seller Category Permissions
// Maps seller business_type → allowed categories per platform area
// ═══════════════════════════════════════════════════════════════

/**
 * Map: business_type → {
 *   marketplace: string[]   — allowed product categories
 *   services:    string[]   — allowed service categories
 *   realestate:  boolean    — can list properties
 * }
 * Admins bypass all checks (handled separately).
 */
export const SELLER_PERMISSIONS = {
  'Fashion & Clothing': {
    marketplace: ['Fashion','Men Fashion','Women Fashion','Kids Fashion','Shoes','Bags & Accessories','Jewelry & Watches'],
    services:    ['Tailoring'],
    realestate:  false,
  },
  'Electronics': {
    marketplace: ['Electronics','Phones & Tablets','Computers & Laptops','TV & Audio','Cameras','Gaming'],
    services:    ['IT & Tech','Electrical'],
    realestate:  false,
  },
  'Food & Beverages': {
    marketplace: ['Food','Groceries','Beverages'],
    services:    ['Other'],
    realestate:  false,
  },
  'Beauty & Health': {
    marketplace: ['Beauty','Health & Wellness','Perfumes'],
    services:    ['Beauty'],
    realestate:  false,
  },
  'Home & Living': {
    marketplace: ['Home & Garden','Furniture','Kitchen & Dining','Bedding & Bath','Home Decor','Appliances'],
    services:    ['Cleaning','Plumbing','Electrical'],
    realestate:  false,
  },
  'Vehicles': {
    marketplace: ['Vehicles','Cars','Motorcycles','Spare Parts'],
    services:    ['Transport'],
    realestate:  false,
  },
  'Real Estate': {
    marketplace: [],
    services:    [],
    realestate:  true,
  },
  'Services': {
    marketplace: [],
    services:    ['Cleaning','Plumbing','Electrical','Tutoring','Tailoring','Photography','Transport','Beauty','IT & Tech','Other'],
    realestate:  false,
  },
  'Hotel Management': {
    marketplace: [],
    services:    ['Hotel Management'],
    realestate:  false,
  },
  'Other': {
    marketplace: ['Books & Stationery','Toys & Games','Baby Products','Agriculture','Art & Crafts','Other'],
    services:    ['Other'],
    realestate:  false,
  },
};

/**
 * Returns the allowed permissions object for a seller profile.
 * Admins get full access to everything.
 * @param {object} profile — the profile row (needs .role, .business_type)
 */
export function getSellerPerms(profile) {
  if (!profile) return null;
  if (profile.role === 'admin') {
    // Admin can do anything
    return {
      marketplace: null, // null = all
      services:    null,
      realestate:  true,
    };
  }
  if (profile.role !== 'seller') return null;
  const bt = profile.business_type ?? 'Other';
  return SELLER_PERMISSIONS[bt] ?? SELLER_PERMISSIONS['Other'];
}

/**
 * Checks whether a seller is allowed to list in a given area/category.
 * @param {object} profile
 * @param {'marketplace'|'services'|'realestate'} area
 * @param {string} [category] — specific category to check (optional for realestate)
 * @returns {boolean}
 */
export function canSell(profile, area, category = null) {
  if (!profile || profile.role === 'user') return false;
  if (profile.role === 'admin') return true;
  const perms = getSellerPerms(profile);
  if (!perms) return false;

  if (area === 'realestate') return perms.realestate === true;

  const allowed = perms[area];
  if (allowed === null) return true; // admin path
  if (!allowed || allowed.length === 0) return false;
  if (!category) return allowed.length > 0; // at least one category allowed
  return allowed.includes(category);
}

/**
 * Returns the filtered list of category options a seller may choose from.
 * @param {object} profile
 * @param {'marketplace'|'services'} area
 * @param {string[]} allCategories
 * @returns {string[]}
 */
export function getAllowedCategories(profile, area, allCategories) {
  if (!profile) return [];
  if (profile.role === 'admin') return allCategories;
  const perms = getSellerPerms(profile);
  if (!perms) return [];
  if (perms[area] === null) return allCategories;
  return allCategories.filter(c => perms[area].includes(c));
}

/**
 * Human-readable label for the seller's business type and allowed areas.
 * @param {object} profile
 * @returns {string}
 */
export function getSellerBadgeLabel(profile) {
  if (!profile) return '';
  if (profile.role === 'admin') return 'Admin — Full Access';
  const bt = profile.business_type;
  if (!bt) return 'Seller';
  return bt + ' Seller';
}
