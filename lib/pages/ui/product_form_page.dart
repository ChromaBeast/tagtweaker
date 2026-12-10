import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:tag_tweaker/controllers/my_products_controller.dart';
import 'package:tag_tweaker/models/product_model.dart';
import 'package:tag_tweaker/themes/neo_brutal_theme.dart';
import 'package:tag_tweaker/utils/product_validation.dart';
import 'package:tag_tweaker/widgets/common/app_background.dart';
import 'package:tag_tweaker/widgets/custom_network_image.dart';
import 'package:tag_tweaker/widgets/neo_confirm_dialog.dart';
import 'package:tag_tweaker/widgets/neo_text_field.dart';

/// Add or edit one of the merchant's own products.
///
/// Validation is blur-first: a field is checked when the user leaves it, its
/// error clears as soon as they edit it again, and everything is re-checked
/// on submit.
class ProductFormPage extends StatefulWidget {
  /// The product being edited; null when adding a new one.
  final Product? existing;

  const ProductFormPage({super.key, this.existing});

  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  late final MyProductsController _controller = Get.find();
  late final TextEditingController _title;
  late final TextEditingController _brand;
  late final TextEditingController _price;
  late final TextEditingController _description;

  late final String? _newId = widget.existing == null
      ? _controller.newProductId()
      : null;

  String _category = '';
  Uint8List? _photo;
  ProductFormErrors _errors = const ProductFormErrors();

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _title = TextEditingController(text: p?.title ?? '');
    _brand = TextEditingController(
      text: p == null || p.brand == 'Generic' ? '' : p.brand,
    );
    _price = TextEditingController(
      text: p == null
          ? ''
          : (p.price == p.price.roundToDouble()
                ? p.price.toStringAsFixed(0)
                : p.price.toString()),
    );
    _description = TextEditingController(text: p?.description ?? '');
    _category = p?.category ?? '';
  }

  @override
  void dispose() {
    _title.dispose();
    _brand.dispose();
    _price.dispose();
    _description.dispose();
    super.dispose();
  }

  ProductFormErrors _validate() => validateProductForm(
    title: _title.text,
    category: _category,
    priceText: _price.text,
    brand: _brand.text,
    description: _description.text,
  );

  /// Shows only the error for [field], leaving other fields untouched.
  void _validateField(String field) {
    final all = _validate();
    setState(() {
      _errors = ProductFormErrors(
        title: field == 'title' ? all.title : _errors.title,
        category: field == 'category' ? all.category : _errors.category,
        price: field == 'price' ? all.price : _errors.price,
        brand: field == 'brand' ? all.brand : _errors.brand,
        description: field == 'description'
            ? all.description
            : _errors.description,
      );
    });
  }

  /// Clears the error for [field] while the user fixes it.
  void _clearError(String field) {
    final e = _errors;
    if ((field == 'title' && e.title == null) ||
        (field == 'category' && e.category == null) ||
        (field == 'price' && e.price == null) ||
        (field == 'brand' && e.brand == null) ||
        (field == 'description' && e.description == null)) {
      return;
    }
    setState(() {
      _errors = ProductFormErrors(
        title: field == 'title' ? null : e.title,
        category: field == 'category' ? null : e.category,
        price: field == 'price' ? null : e.price,
        brand: field == 'brand' ? null : e.brand,
        description: field == 'description' ? null : e.description,
      );
    });
  }

  Future<void> _pickPhoto() async {
    try {
      final bytes = await _controller.pickPhoto();
      if (bytes != null && mounted) setState(() => _photo = bytes);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open your photos. Try again.')),
      );
    }
  }

  Future<void> _submit() async {
    final errors = _validate();
    setState(() => _errors = errors);
    if (!errors.isValid) return;

    final saved = await _controller.save(
      existing: widget.existing,
      newId: _newId,
      title: _title.text,
      category: _category,
      priceText: _price.text,
      brand: _brand.text,
      description: _description.text,
      photo: _photo,
    );
    if (saved != null) Get.back<void>();
  }

  Future<void> _confirmDelete() async {
    final product = widget.existing!;
    final confirmed = await NeoConfirmDialog.show(
      context,
      title: 'DELETE ${product.title.toUpperCase()}?',
      message:
          'This removes the product and its photo, and takes it out of your '
          'current quote. Saved quotations keep their prices.',
      confirmLabel: 'DELETE PRODUCT',
      destructive: true,
    );
    if (!confirmed) return;
    if (await _controller.delete(product)) Get.back<void>();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NeoBrutalColors.background,
      body: Stack(
        children: [
          const AppBackground(),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildPhotoPicker(),
                        const SizedBox(height: 24),
                        NeoTextField(
                          key: const Key('titleField'),
                          label: 'PRODUCT NAME',
                          controller: _title,
                          hintText: 'e.g. Wireless headphones',
                          maxLength: ProductLimits.titleMax + 20,
                          textCapitalization: TextCapitalization.sentences,
                          errorText: _errors.title,
                          onChanged: (_) => _clearError('title'),
                          onBlur: () => _validateField('title'),
                        ),
                        const SizedBox(height: 20),
                        _buildCategoryChips(),
                        const SizedBox(height: 20),
                        NeoTextField(
                          key: const Key('priceField'),
                          label: 'PRICE',
                          controller: _price,
                          prefixText: '₹',
                          hintText: '1499',
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,]'),
                            ),
                          ],
                          errorText: _errors.price,
                          onChanged: (_) => _clearError('price'),
                          onBlur: () => _validateField('price'),
                        ),
                        const SizedBox(height: 20),
                        NeoTextField(
                          key: const Key('brandField'),
                          label: 'BRAND (OPTIONAL)',
                          controller: _brand,
                          maxLength: ProductLimits.brandMax + 10,
                          textCapitalization: TextCapitalization.words,
                          errorText: _errors.brand,
                          onChanged: (_) => _clearError('brand'),
                          onBlur: () => _validateField('brand'),
                        ),
                        const SizedBox(height: 20),
                        NeoTextField(
                          key: const Key('descriptionField'),
                          label: 'DESCRIPTION (OPTIONAL)',
                          controller: _description,
                          hintText: 'Key features, warranty, colours…',
                          maxLines: 5,
                          maxLength: ProductLimits.descriptionMax + 100,
                          textCapitalization: TextCapitalization.sentences,
                          errorText: _errors.description,
                          onChanged: (_) => _clearError('description'),
                          onBlur: () => _validateField('description'),
                        ),
                        const SizedBox(height: 32),
                        _buildSubmit(),
                        if (_isEditing) ...[
                          const SizedBox(height: 16),
                          _buildDelete(),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: NeoBrutalColors.background,
        border: Border(
          bottom: BorderSide(color: NeoBrutalColors.white, width: 4),
        ),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Back',
            child: GestureDetector(
              key: const Key('formBack'),
              onTap: Get.back,
              child: Container(
                width: 48,
                height: 48,
                decoration: NeoBrutalTheme.brutalBox(
                  color: NeoBrutalColors.white,
                  borderColor: NeoBrutalColors.black,
                  shadowColor: NeoBrutalColors.black,
                ),
                child: const Icon(
                  Icons.arrow_back,
                  color: NeoBrutalColors.black,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Text(
            _isEditing ? 'EDIT\nPRODUCT' : 'ADD\nPRODUCT',
            style: NeoBrutalTheme.heading.copyWith(
              fontSize: 24,
              height: 0.9,
              shadows: const [
                Shadow(offset: Offset(2, 2), color: NeoBrutalColors.lime),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoPicker() {
    final existingUrl = widget.existing?.thumbnail ?? '';
    final Widget preview;
    if (_photo != null) {
      preview = Image.memory(_photo!, fit: BoxFit.contain);
    } else if (existingUrl.isNotEmpty) {
      preview = CustomNetworkImage(existingUrl, fit: BoxFit.contain);
    } else {
      preview = const Icon(
        Icons.add_a_photo_outlined,
        size: 48,
        color: NeoBrutalColors.lightGrey,
      );
    }
    final hasPhoto = _photo != null || existingUrl.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'PHOTO (OPTIONAL)',
          style: NeoBrutalTheme.heading.copyWith(
            fontSize: 12,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          key: const Key('photoPicker'),
          onTap: _pickPhoto,
          child: Container(
            height: 180,
            padding: const EdgeInsets.all(12),
            alignment: Alignment.center,
            decoration: NeoBrutalTheme.brutalBox(
              color: NeoBrutalColors.white,
              borderColor: NeoBrutalColors.black,
              shadowColor: NeoBrutalColors.lime,
            ),
            child: preview,
          ),
        ),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: _pickPhoto,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            decoration: NeoBrutalTheme.brutalBox(
              color: NeoBrutalColors.white,
              borderColor: NeoBrutalColors.black,
              shadowColor: NeoBrutalColors.black,
              shadowOffset: 2,
              borderWidth: 3,
            ),
            child: Text(
              hasPhoto ? 'CHANGE PHOTO' : 'CHOOSE PHOTO',
              style: NeoBrutalTheme.heading.copyWith(
                fontSize: 14,
                color: NeoBrutalColors.black,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryChips() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'CATEGORY',
          style: NeoBrutalTheme.heading.copyWith(
            fontSize: 12,
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final category in Product.categories)
              Semantics(
                button: true,
                selected: _category == category,
                label: category,
                child: GestureDetector(
                  key: Key('category_$category'),
                  onTap: () {
                    setState(() => _category = category);
                    _clearError('category');
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    alignment: Alignment.center,
                    decoration: NeoBrutalTheme.brutalBox(
                      color: _category == category
                          ? NeoBrutalColors.lime
                          : NeoBrutalColors.white,
                      borderColor: NeoBrutalColors.black,
                      borderWidth: 3,
                      shadowColor: NeoBrutalColors.black,
                      shadowOffset: _category == category ? 0 : 3,
                    ),
                    child: Text(
                      category.toUpperCase(),
                      style: NeoBrutalTheme.heading.copyWith(
                        fontSize: 13,
                        color: NeoBrutalColors.black,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        if (_errors.category != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.error_outline,
                size: 16,
                color: NeoBrutalColors.orange,
              ),
              const SizedBox(width: 6),
              Text(
                _errors.category!,
                style: NeoBrutalTheme.body.copyWith(
                  fontSize: 13,
                  color: NeoBrutalColors.orange,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSubmit() {
    return Obx(() {
      final busy = _controller.isBusy.value;
      return GestureDetector(
        key: const Key('saveProduct'),
        onTap: busy ? null : _submit,
        child: Opacity(
          opacity: busy ? 0.6 : 1,
          child: Container(
            height: 56,
            alignment: Alignment.center,
            decoration: NeoBrutalTheme.brutalBox(
              color: NeoBrutalColors.purple,
              borderColor: NeoBrutalColors.black,
              shadowColor: NeoBrutalColors.lime,
              shadowOffset: 4,
            ),
            child: Text(
              busy ? 'SAVING…' : (_isEditing ? 'SAVE CHANGES' : 'ADD PRODUCT'),
              style: NeoBrutalTheme.heading.copyWith(fontSize: 16),
            ),
          ),
        ),
      );
    });
  }

  Widget _buildDelete() {
    return Obx(() {
      final busy = _controller.isBusy.value;
      return GestureDetector(
        key: const Key('deleteProduct'),
        onTap: busy ? null : _confirmDelete,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: NeoBrutalTheme.brutalBox(
            color: NeoBrutalColors.orange,
            borderColor: NeoBrutalColors.black,
            shadowColor: NeoBrutalColors.black,
            shadowOffset: 4,
          ),
          child: Text(
            'DELETE PRODUCT',
            style: NeoBrutalTheme.heading.copyWith(
              fontSize: 16,
              color: NeoBrutalColors.black,
            ),
          ),
        ),
      );
    });
  }
}
