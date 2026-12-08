const { getSupabase, uploadImageToStorage } = require('../config/supabase');

function formatPackageWithItems(pkg) {
  const defaultItems = (pkg.package_items || []).map((pi) => ({
    quantity: pi.quantity,
    ...(pi.service_items || {}),
  }));
  const { package_items, ...rest } = pkg;
  return {
    ...rest,
    base_price: Number(rest.base_price),
    rating: Number(rest.rating || 4.9),
    guest_range: rest.guest_range || '50–150 khách',
    default_items: defaultItems,
  };
}

exports.getPackages = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { category, search } = req.query;

    let query = supabase
      .from('event_packages')
      .select(
        `
        *,
        package_items (
          quantity,
          service_items (*)
        )
      `
      )
      .eq('is_active', true)
      .order('created_at', { ascending: false });

    if (category && category !== 'Tất cả') {
      query = query.eq('category', category);
    }
    if (search) {
      query = query.ilike('name', `%${search.trim()}%`);
    }

    const { data, error } = await query;
    if (error) throw error;

    return res.json({
      packages: (data || []).map(formatPackageWithItems),
    });
  } catch (err) {
    return next(err);
  }
};

exports.getPackageById = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data, error } = await supabase
      .from('event_packages')
      .select(
        `
        *,
        package_items (
          quantity,
          service_items (*)
        )
      `
      )
      .eq('id', req.params.id)
      .single();

    if (error || !data) {
      return res.status(404).json({ message: 'Không tìm thấy gói sự kiện.' });
    }

    return res.json({ package: formatPackageWithItems(data) });
  } catch (err) {
    return next(err);
  }
};

exports.createPackage = async (req, res, next) => {
  try {
    const { name, category, description, base_price, guest_range } = req.body;
    if (!name || !category || base_price === undefined) {
      return res.status(400).json({ message: 'Thiếu thông tin tên, danh mục hoặc giá gói.' });
    }

    const supabase = getSupabase();
    let image_url = req.body.image_url || null;
    if (req.file) {
      image_url = await uploadImageToStorage(req.file, 'packages');
    }

    const { data, error } = await supabase
      .from('event_packages')
      .insert({
        name: name.trim(),
        category: category.trim(),
        description: description || '',
        base_price: Number(base_price),
        guest_range: guest_range || '50–150 khách',
        image_url,
      })
      .select()
      .single();

    if (error) throw error;
    return res.status(201).json({ message: 'Tạo gói sự kiện thành công.', package: data });
  } catch (err) {
    return next(err);
  }
};

exports.updatePackage = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const updates = { updated_at: new Date().toISOString() };

    ['name', 'category', 'description', 'guest_range', 'is_active'].forEach((field) => {
      if (req.body[field] !== undefined) updates[field] = req.body[field];
    });
    if (req.body.base_price !== undefined) {
      updates.base_price = Number(req.body.base_price);
    }
    if (req.file) {
      updates.image_url = await uploadImageToStorage(req.file, 'packages');
    }

    const { data, error } = await supabase
      .from('event_packages')
      .update(updates)
      .eq('id', req.params.id)
      .select()
      .single();

    if (error) throw error;
    return res.json({ message: 'Cập nhật gói thành công.', package: data });
  } catch (err) {
    return next(err);
  }
};

exports.deletePackage = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { error } = await supabase
      .from('event_packages')
      .update({ is_active: false })
      .eq('id', req.params.id);

    if (error) throw error;
    return res.json({ message: 'Đã ẩn gói sự kiện.' });
  } catch (err) {
    return next(err);
  }
};

exports.getAllServiceItems = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { category } = req.query;

    let query = supabase
      .from('service_items')
      .select('*')
      .eq('is_active', true)
      .order('category', { ascending: true });

    if (category && category !== 'Tất cả') {
      query = query.eq('category', category);
    }

    const { data, error } = await query;
    if (error) throw error;

    return res.json({
      items: (data || []).map((item) => ({
        ...item,
        unit_price: Number(item.unit_price),
      })),
    });
  } catch (err) {
    return next(err);
  }
};

exports.createServiceItem = async (req, res, next) => {
  try {
    const { name, category, description, unit_price, unit } = req.body;
    if (!name || !category || unit_price === undefined) {
      return res.status(400).json({ message: 'Thiếu thông tin hạng mục dịch vụ.' });
    }

    const supabase = getSupabase();
    let image_url = req.body.image_url || null;
    if (req.file) {
      image_url = await uploadImageToStorage(req.file, 'items');
    }

    const { data, error } = await supabase
      .from('service_items')
      .insert({
        name: name.trim(),
        category: category.trim(),
        description: description || '',
        unit_price: Number(unit_price),
        unit: unit || 'gói',
        image_url,
      })
      .select()
      .single();

    if (error) throw error;
    return res.status(201).json({ message: 'Tạo hạng mục thành công.', item: data });
  } catch (err) {
    return next(err);
  }
};

exports.updateServiceItem = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const updates = {};
    ['name', 'category', 'description', 'unit', 'is_active'].forEach((field) => {
      if (req.body[field] !== undefined) updates[field] = req.body[field];
    });
    if (req.body.unit_price !== undefined) updates.unit_price = Number(req.body.unit_price);

    const { data, error } = await supabase
      .from('service_items')
      .update(updates)
      .eq('id', req.params.id)
      .select()
      .single();

    if (error) throw error;
    return res.json({ message: 'Cập nhật hạng mục thành công.', item: data });
  } catch (err) {
    return next(err);
  }
};

exports.deleteServiceItem = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { error } = await supabase
      .from('service_items')
      .update({ is_active: false })
      .eq('id', req.params.id);

    if (error) throw error;
    return res.json({ message: 'Đã ẩn hạng mục dịch vụ.' });
  } catch (err) {
    return next(err);
  }
};

// Customer Favorites
exports.getMyFavorites = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data, error } = await supabase
      .from('favorites')
      .select('package_id, event_packages(*)')
      .eq('user_id', req.user.id)
      .order('created_at', { ascending: false });

    if (error) throw error;
    const packages = (data || [])
      .map((f) => f.event_packages)
      .filter(Boolean)
      .map((p) => ({
        ...p,
        base_price: Number(p.base_price),
        rating: Number(p.rating || 4.9),
        guest_range: p.guest_range || '50–150 khách',
      }));

    return res.json({ packages });
  } catch (err) {
    return next(err);
  }
};

exports.toggleFavorite = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const packageId = req.params.id;
    const { data: existing } = await supabase
      .from('favorites')
      .select('package_id')
      .eq('user_id', req.user.id)
      .eq('package_id', packageId)
      .maybeSingle();

    if (existing) {
      await supabase
        .from('favorites')
        .delete()
        .eq('user_id', req.user.id)
        .eq('package_id', packageId);
      return res.json({ isFavorite: false, message: 'Đã bỏ khỏi danh sách yêu thích.' });
    }

    await supabase.from('favorites').insert({
      user_id: req.user.id,
      package_id: packageId,
    });
    return res.json({ isFavorite: true, message: 'Đã lưu gói vào yêu thích.' });
  } catch (err) {
    return next(err);
  }
};
