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
    const { name, category, description, base_price } = req.body;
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

    ['name', 'category', 'description', 'is_active'].forEach((field) => {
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
