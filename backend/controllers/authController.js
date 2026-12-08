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

exports.getProfile = async (req, res, next) => {
  try {
    const supabase = getSupabase();
    const { data: user, error } = await supabase
      .from('users')
      .select('id, full_name, email, phone, role, avatar_url, created_at')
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
      .select('id, full_name, email, phone, role, avatar_url, created_at')
      .single();

    if (error) throw error;
    return res.json({ message: 'Cập nhật hồ sơ thành công.', user });
  } catch (err) {
    return next(err);
  }
};
