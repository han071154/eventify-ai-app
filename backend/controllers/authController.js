const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { getSupabase, uploadImageToStorage } = require('../config/supabase');

function signToken(user) {
  return jwt.sign(
    { id: user.id, email: user.email, role: user.role },
    process.env.JWT_SECRET,
    { expiresIn: process.env.JWT_EXPIRES_IN || '7d' }
  );
}

function sanitizeUser(user) {
  if (!user) return null;
  const { password_hash, ...safe } = user;
  return safe;
}

exports.register = async (req, res, next) => {
  try {
    const { full_name, email, password, phone } = req.body;
    if (!full_name || !email || !password) {
      return res.status(400).json({ message: 'Vui lòng nhập đầy đủ họ tên, email và mật khẩu.' });
    }
    if (password.length < 6) {
      return res.status(400).json({ message: 'Mật khẩu phải có ít nhất 6 ký tự.' });
    }

    const supabase = getSupabase();
    const normalizedEmail = email.trim().toLowerCase();

    const { data: existing } = await supabase
      .from('users')
      .select('id')
      .eq('email', normalizedEmail)
      .maybeSingle();

    if (existing) {
      return res.status(409).json({ message: 'Email này đã được đăng ký.' });
    }

    const password_hash = await bcrypt.hash(password, 10);
    const { data: newUser, error } = await supabase
      .from('users')
      .insert({
        full_name: full_name.trim(),
        email: normalizedEmail,
        password_hash,
        phone: phone ? phone.trim() : null,
        role: 'customer',
        is_active: true,
      })
      .select()
      .single();

    if (error) throw error;

    const token = signToken(newUser);
    return res.status(201).json({
      message: 'Đăng ký thành công.',
      token,
      user: sanitizeUser(newUser),
    });
  } catch (err) {
    return next(err);
  }
};

exports.login = async (req, res, next) => {
  try {
    const { email, password } = req.body;
    if (!email || !password) {
      return res.status(400).json({ message: 'Vui lòng nhập email và mật khẩu.' });
    }

    const supabase = getSupabase();
    const { data: user, error } = await supabase
      .from('users')
      .select('*')
      .eq('email', email.trim().toLowerCase())
      .maybeSingle();

    if (error) throw error;
    if (!user) {
      return res.status(401).json({ message: 'Email hoặc mật khẩu không chính xác.' });
    }
    if (user.is_active === false) {
      return res.status(403).json({ message: 'Tài khoản của bạn đã bị khóa bởi quản trị viên.' });
    }

    const isMatch = await bcrypt.compare(password, user.password_hash);
    if (!isMatch) {
      return res.status(401).json({ message: 'Email hoặc mật khẩu không chính xác.' });
    }

    const token = signToken(user);
    return res.json({
      message: 'Đăng nhập thành công.',
      token,
      user: sanitizeUser(user),
    });
  } catch (err) {
    return next(err);
  }
};

exports.googleLogin = async (req, res, next) => {
  try {
    const { idToken, email, full_name, avatar_url } = req.body;
    let verifiedEmail = email ? email.trim().toLowerCase() : null;
    let verifiedName = full_name ? full_name.trim() : null;
    let verifiedAvatar = avatar_url || null;

    // Xác thực idToken với Google nếu có truyền idToken
    if (idToken) {
      const resp = await fetch(
        `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(idToken)}`
      );
      if (!resp.ok) {
        return res.status(401).json({ message: 'Google ID Token không hợp lệ.' });
      }
      const payload = await resp.json();
      if (payload.email) verifiedEmail = payload.email.toLowerCase();
      if (payload.name) verifiedName = payload.name;
      if (payload.picture) verifiedAvatar = payload.picture;
    }

    if (!verifiedEmail) {
      return res.status(400).json({ message: 'Thiếu thông tin email từ tài khoản Google.' });
    }

    const supabase = getSupabase();
    let { data: user } = await supabase
      .from('users')
      .select('*')
      .eq('email', verifiedEmail)
      .maybeSingle();

    if (user && user.is_active === false) {
      return res.status(403).json({ message: 'Tài khoản của bạn đã bị khóa bởi quản trị viên.' });
    }

    if (!user) {
      const { data: created, error: createErr } = await supabase
        .from('users')
        .insert({
          full_name: verifiedName || verifiedEmail.split('@')[0],
          email: verifiedEmail,
          password_hash: 'GOOGLE_OAUTH',
          avatar_url: verifiedAvatar,
          role: 'customer',
          is_active: true,
        })
        .select()
        .single();
      if (createErr) throw createErr;
      user = created;
    }

    const token = signToken(user);
    return res.json({
      message: 'Đăng nhập Google thành công.',
      token,
      user: sanitizeUser(user),
    });
  } catch (err) {
    return next(err);
  }
};

exports.getProfile = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data: user, error } = await supabase
      .from('users')
      .select('id, full_name, email, phone, role, avatar_url, is_active, created_at')
      .eq('id', req.user.id)
      .single();

    if (error) throw error;
    return res.json({ user });
  } catch (err) {
    return next(err);
  }
};

exports.updateProfile = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const updates = { updated_at: new Date().toISOString() };

    if (req.body.full_name) updates.full_name = req.body.full_name.trim();
    if (req.body.phone !== undefined) updates.phone = req.body.phone.trim();
    if (req.file) {
      updates.avatar_url = await uploadImageToStorage(req.file, 'avatars');
    }

    const { data: user, error } = await supabase
      .from('users')
      .update(updates)
      .eq('id', req.user.id)
      .select('id, full_name, email, phone, role, avatar_url, is_active, created_at')
      .single();

    if (error) throw error;
    return res.json({ message: 'Cập nhật hồ sơ thành công.', user });
  } catch (err) {
    return next(err);
  }
};

// Admin: Lấy danh sách tài khoản (hỗ trợ lọc ?role=staff)
exports.listUsers = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    let query = supabase
      .from('users')
      .select('id, full_name, email, phone, role, avatar_url, is_active, created_at')
      .order('created_at', { ascending: false });

    if (req.query.role) {
      query = query.eq('role', req.query.role);
    }

    const { data, error } = await query;
    if (error) throw error;
    return res.json({ users: data || [] });
  } catch (err) {
    return next(err);
  }
};

// Admin: Tạo tài khoản Staff
exports.createStaff = async (req, res, next) => {
  try {
    const { full_name, email, password, phone } = req.body;
    if (!full_name || !email || !password) {
      return res.status(400).json({ message: 'Thiếu họ tên, email hoặc mật khẩu cho nhân viên.' });
    }

    const supabase = getSupabase();
    const normalizedEmail = email.trim().toLowerCase();
    const { data: existing } = await supabase
      .from('users')
      .select('id')
      .eq('email', normalizedEmail)
      .maybeSingle();

    if (existing) {
      return res.status(409).json({ message: 'Email này đã tồn tại.' });
    }

    const password_hash = await bcrypt.hash(password, 10);
    const { data: staff, error } = await supabase
      .from('users')
      .insert({
        full_name: full_name.trim(),
        email: normalizedEmail,
        password_hash,
        phone: phone ? phone.trim() : null,
        role: 'staff',
        is_active: true,
      })
      .select('id, full_name, email, phone, role, is_active, created_at')
      .single();

    if (error) throw error;
    return res.status(201).json({ message: 'Tạo tài khoản nhân viên thành công.', user: staff });
  } catch (err) {
    return next(err);
  }
};

// Admin: Khóa / Mở khóa tài khoản
exports.toggleUserActive = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data: target, error: findErr } = await supabase
      .from('users')
      .select('id, is_active, role')
      .eq('id', req.params.id)
      .single();

    if (findErr || !target) {
      return res.status(404).json({ message: 'Không tìm thấy người dùng.' });
    }
    if (target.id === req.user.id) {
      return res.status(400).json({ message: 'Không thể tự khóa tài khoản của chính mình.' });
    }

    const { data: updated, error } = await supabase
      .from('users')
      .update({ is_active: !target.is_active, updated_at: new Date().toISOString() })
      .eq('id', target.id)
      .select('id, full_name, email, phone, role, is_active')
      .single();

    if (error) throw error;
    return res.json({ message: 'Đã cập nhật trạng thái tài khoản.', user: updated });
  } catch (err) {
    return next(err);
  }
};
