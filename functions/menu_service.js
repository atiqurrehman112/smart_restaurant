import { staffActor, membership } from './staff_security.js';
import { actor, input, text, integer, boolean, validId, fail, stamp, rate } from './commerce_security.js';

export const imageAssets = ['burgers', 'pizza', 'pasta', 'grill', 'pakistani', 'starters', 'drinks', 'desserts'].map(name => `assets/images/food/${name}.jpg`);
function nutrition(value) {
  input(value, ['calories','protein','carbs','fat','weight','ingredients','allergens']);
  const result = {};
  for (const [key, field] of Object.entries(value)) {
    if (['ingredients','allergens'].includes(key)) {
      result[key] = text(field, key === 'ingredients' ? 600 : 300);
    } else {
      if (!Number.isFinite(field) || field < 0 || field > 10000 || (key === 'weight' && !field)) {
        fail('invalid-argument','Invalid per-serving nutrition.');
      }
      result[key] = field;
    }
  }
  return result;
}
export function validateItem(data) {
  input(data, ['id', 'categoryId', 'name', 'description', 'priceMinor', 'imageAsset', 'preparationMinutes', 'available', 'featured', 'popular', 'chefSpecial', 'archived', 'options', 'nutrition']);
  if (!validId(data.id) || !validId(data.categoryId) || !imageAssets.includes(data.imageAsset)) fail('invalid-argument', 'Choose a valid item, category and bundled image.');
  if (!Array.isArray(data.options) || data.options.length > 20) fail('invalid-argument', 'Use at most 20 options.');
  const ids = new Set();
  const options = data.options.map(option => {
    input(option, ['id', 'name', 'kind', 'priceDeltaMinor', 'available']);
    if (!validId(option.id) || ids.has(option.id) || !['size', 'addOn'].includes(option.kind)) fail('invalid-argument', 'Option IDs must be unique and their types supported.');
    ids.add(option.id);
    return { id: option.id, name: text(option.name, 60), kind: option.kind, priceDeltaMinor: integer(option.priceDeltaMinor, 10000000), available: boolean(option.available) };
  });
  return { ...(data.nutrition === undefined ? {} : {nutrition: nutrition(data.nutrition)}), id: data.id, categoryId: data.categoryId, name: text(data.name, 80), description: text(data.description, 400),
    priceMinor: integer(data.priceMinor, 100000000), imageAsset: data.imageAsset, preparationMinutes: integer(data.preparationMinutes, 180, 1),
    available: boolean(data.available), featured: boolean(data.featured), popular: boolean(data.popular), chefSpecial: boolean(data.chefSpecial), archived: boolean(data.archived), options };
}
export function createMenuService(db) {
  async function save(auth, data, kind, validate) {
    const user = await staffActor(db, auth, ['admin']); const value = validate(data); await rate(db, user.uid, 'menu-manage', 40);
    const root = db.doc(`restaurants/${user.restaurantId}`); const ref = root.collection(kind).doc(value.id);
    await db.runTransaction(async tx => {
      await membership(tx, db, user);
      const [restaurant, old, metadata] = await tx.getAll(root, ref, root.collection('menuMetadata').doc('current'));
      if (!restaurant.exists) fail('not-found', 'The assigned restaurant is unavailable.');
      if (kind === 'menuItems') {
        const category = (await tx.get(root.collection('menuCategories').doc(value.categoryId))).data();
        if (!category || category.archived) fail('failed-precondition', 'Choose an active category.');
      }
      // Re-read on each transaction attempt. Only an explicit empty map clears it.
      const prior = kind === 'menuItems' && old.data()?.nutrition;
      tx.set(ref, { ...(prior ? {nutrition: prior} : {}), ...value, restaurantId: user.restaurantId, createdAt: old.data()?.createdAt ?? stamp(), updatedAt: stamp() });
      tx.set(root.collection('menuMetadata').doc('current'), { revision: (metadata.data()?.revision ?? 0) + 1, updatedAt: stamp() });
      tx.create(db.collection('auditLogs').doc(), { actorUid: user.uid, restaurantId: user.restaurantId, action: `${kind}.saved`, resourceId: value.id, createdAt: stamp() });
    });
    return { saved: true, id: value.id };
  }
  return {
    saveMenuItem: (auth, data) => save(auth, data, 'menuItems', validateItem),
    saveMenuCategory: (auth, data) => save(auth, data, 'menuCategories', value => {
      input(value, ['id', 'name', 'sortOrder', 'archived']);
      if (!validId(value.id)) fail('invalid-argument', 'Use a valid category ID.');
      return { id: value.id, name: text(value.name, 60), sortOrder: integer(value.sortOrder, 999), archived: boolean(value.archived) };
    }),
    saveOrderingSettings: (auth, data) => save(auth, { ...data, id: 'current' }, 'orderingSettings', value => {
      input(value, ['id', 'enabled', 'chargesMinor', 'currency']);
      if (value.currency !== 'PKR') fail('invalid-argument', 'This phase supports PKR only.');
      return { id: 'current', enabled: boolean(value.enabled), chargesMinor: integer(value.chargesMinor, 10000000), currency: 'PKR' };
    }),
  };
}
