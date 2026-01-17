import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

final getIt = GetIt.instance;

void setupDI() {
  getIt.registerLazySingleton<Dio>(() => Dio(BaseOptions(baseUrl: 'https://fakestoreapi.com')));
  getIt.registerLazySingleton<ProductRepository>(() => ProductRepositoryImpl(getIt<Dio>()));
  getIt.registerFactory<ProductCubit>(() => ProductCubit(getIt<ProductRepository>()));
}


class Product {
  final int id;
  final String title;
  final double price;
  final String image;
  final String category;
  final double rating;
  final String description;

  Product({
    required this.id, required this.title, required this.price,
    required this.image, required this.category, required this.rating,
    required this.description,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'],
      title: json['title'],
      price: (json['price'] as num).toDouble(),
      image: json['image'],
      category: json['category'],
      rating: (json['rating']['rate'] as num).toDouble(),
      description: json['description'] ?? "",
    );
  }
}

abstract class ProductRepository {
  Future<List<Product>> fetchProducts();
}

class ProductRepositoryImpl implements ProductRepository {
  final Dio dio;
  ProductRepositoryImpl(this.dio);
  @override
  Future<List<Product>> fetchProducts() async =>
      (await dio.get('/products')).data.map<Product>((e) => Product.fromJson(e)).toList();
}


class ProductState {
  final List<Product> products;
  final List<Product> cart;
  final bool isLoading;
  final bool isDarkMode;
  ProductState({this.products = const [], this.cart = const [], this.isLoading = false, this.isDarkMode = false});
}

class ProductCubit extends Cubit<ProductState> {
  final ProductRepository repo;
  ProductCubit(this.repo) : super(ProductState());

  Future<void> load() async {
    emit(ProductState(isLoading: true, isDarkMode: state.isDarkMode, cart: state.cart));
    try {
      final data = await repo.fetchProducts();
      emit(ProductState(products: data, isLoading: false, isDarkMode: state.isDarkMode, cart: state.cart));
    } catch (e) {
      emit(ProductState(products: [], isLoading: false, isDarkMode: state.isDarkMode, cart: state.cart));
    }
  }

  void toggleTheme() => emit(ProductState(products: state.products, cart: state.cart, isDarkMode: !state.isDarkMode));
  void addToCart(Product p) => emit(ProductState(products: state.products, cart: [...state.cart, p], isDarkMode: state.isDarkMode));
  void removeFromCart(int id) {
    final updatedCart = List<Product>.from(state.cart)..removeWhere((p) => p.id == id);
    emit(ProductState(products: state.products, cart: updatedCart, isDarkMode: state.isDarkMode));
  }
}


void main() {
  WidgetsFlutterBinding.ensureInitialized();
  setupDI();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => getIt<ProductCubit>()..load(),
      child: BlocBuilder<ProductCubit, ProductState>(
        builder: (context, state) {
          return ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (context, child) => MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: state.isDarkMode ? ThemeData.dark() : ThemeData.light(),
              home: const MainLayout(),
            ),
          );
        },
      ),
    );
  }
}

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});
  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<ProductCubit>();
    final state = cubit.state;

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          icon: Icon(state.isDarkMode ? Icons.light_mode : Icons.dark_mode),
          onPressed: () => cubit.toggleTheme(),
        ),
        title: Text("Elevate Shop", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp)),
      ),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Stack(
        children: [
          IndexedStack(
            index: _index,
            children: [
              _buildGrid(state.products.where((p) => p.category.contains("clothing") || p.title.toLowerCase().contains("shoe")).toList()),
              _buildGrid(state.products.where((p) => p.category.contains("jewel")).toList()),
              _buildGrid(state.products.where((p) => p.category == "electronics").toList()),
              _buildCart(state.cart),
            ],
          ),
          Positioned(
            bottom: 25.h,
            left: 20.w,
            right: 20.w,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(35.r),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(
                  height: 80.h,
                  decoration: BoxDecoration(
                    color: state.isDarkMode
                        ? Colors.black.withOpacity(0.55)
                        : Colors.white.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(35.r),
                    border: Border.all(color: Colors.white.withOpacity(0.2), width: 1.5),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _navItem(Icons.checkroom, "Clothes", 0),
                      _navItem(Icons.watch, "Accessories", 1),
                      _navItem(Icons.devices, "Devices", 2),
                      _navItem(Icons.shopping_cart, "Cart", 3, cartCount: state.cart.length),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navItem(IconData icon, String label, int index, {int cartCount = 0}) {
    bool isSelected = _index == index;
    return GestureDetector(
      onTap: () => setState(() => _index = index),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 70.w,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Badge(
              isLabelVisible: cartCount > 0 && index == 3,
              label: Text("$cartCount", style: const TextStyle(fontSize: 10)),
              child: Icon(
                  icon,
                  color: isSelected ? Colors.blueAccent : Colors.grey.shade600,
                  size: 24.sp
              ),
            ),
            SizedBox(height: 4.h),
            Text(label, style: TextStyle(
                color: isSelected ? Colors.blueAccent : Colors.grey.shade600,
                fontSize: 11.sp,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal
            )),
          ],
        ),
      ),
    );
  }

  Widget _buildGrid(List<Product> list) {
    if (list.isEmpty) return const Center(child: Text("No items found"));
    return GridView.builder(
      padding: EdgeInsets.fromLTRB(12.w, 12.h, 12.w, 120.h),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, childAspectRatio: 0.72, crossAxisSpacing: 10, mainAxisSpacing: 10),
      itemCount: list.length,
      itemBuilder: (context, i) => _ProductCard(product: list[i]),
    );
  }

  Widget _buildCart(List<Product> cart) {
    if (cart.isEmpty) return const Center(child: Text("Your cart is empty!"));
    return ListView.builder(
      padding: EdgeInsets.only(bottom: 120.h),
      itemCount: cart.length,
      itemBuilder: (context, i) => ListTile(
        onTap: () => _showDetails(context, cart[i]),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(cart[i].image, width: 45, height: 45, fit: BoxFit.contain),
        ),
        title: Text(cart[i].title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text("EGP ${cart[i].price}", style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          onPressed: () => context.read<ProductCubit>().removeFromCart(cart[i].id),
        ),
      ),
    );
  }

  void _showDetails(BuildContext context, Product p) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        title: Text(p.title, style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CachedNetworkImage(imageUrl: p.image, height: 160.h, fit: BoxFit.contain),
            SizedBox(height: 12.h),
            Text(p.description, maxLines: 3, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
            SizedBox(height: 8.h),
            Text("EGP ${p.price}", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text("Close"))],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  final Product product;
  const _ProductCard({required this.product});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(15.r),
        border: Border.all(color: Colors.grey.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Expanded(child: Padding(padding: const EdgeInsets.all(12.0), child: CachedNetworkImage(imageUrl: product.image, fit: BoxFit.contain))),
          Padding(
            padding: EdgeInsets.all(8.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.sp)),
                Text("EGP ${product.price}", style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(children: [const Icon(Icons.star, color: Colors.amber, size: 14), Text(" ${product.rating}", style: TextStyle(fontSize: 11.sp))]),
                    GestureDetector(
                      onTap: () {
                        context.read<ProductCubit>().addToCart(product);
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Added to cart!"), duration: Duration(milliseconds: 500)));
                      },
                      child: const CircleAvatar(radius: 13, backgroundColor: Color(0xFF004182), child: Icon(Icons.add, color: Colors.white, size: 17)),
                    ),
                  ],
                )
              ],
            ),
          )
        ],
      ),
    );
  }
}