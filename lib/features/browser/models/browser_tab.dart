class BrowserTab {
  final String id;
  final String title;
  final String url;
  final bool isModelAssigned;
  final String? modelId;
  final String? modelName;
  final String? thumbnailUrl;
  final bool isUserControlling;
  final bool isIncognito;
  final bool isDesktop;

  BrowserTab({
    required this.id,
    required this.title,
    required this.url,
    this.isModelAssigned = false,
    this.modelId,
    this.modelName,
    this.thumbnailUrl,
    this.isUserControlling = false,
    this.isIncognito = false,
    this.isDesktop = false,
  });

  bool get isSecure => url.startsWith('https://');

  BrowserTab copyWith({
    String? id,
    String? title,
    String? url,
    bool? isModelAssigned,
    String? modelId,
    String? modelName,
    String? thumbnailUrl,
    bool? isUserControlling,
    bool? isIncognito,
    bool? isDesktop,
  }) {
    return BrowserTab(
      id: id ?? this.id,
      title: title ?? this.title,
      url: url ?? this.url,
      isModelAssigned: isModelAssigned ?? this.isModelAssigned,
      modelId: modelId ?? this.modelId,
      modelName: modelName ?? this.modelName,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      isUserControlling: isUserControlling ?? this.isUserControlling,
      isIncognito: isIncognito ?? this.isIncognito,
      isDesktop: isDesktop ?? this.isDesktop,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'url': url,
        'isModelAssigned': isModelAssigned,
        'modelId': modelId,
        'modelName': modelName,
        'thumbnailUrl': thumbnailUrl,
        'isUserControlling': isUserControlling,
        'isIncognito': isIncognito,
        'isDesktop': isDesktop,
      };

  factory BrowserTab.fromJson(Map<String, dynamic> json) => BrowserTab(
        id: json['id'] as String? ?? 'tab_${DateTime.now().millisecondsSinceEpoch}',
        title: json['title'] as String? ?? 'Search',
        url: json['url'] as String? ?? 'https://www.google.com/?igu=1',
        isModelAssigned: json['isModelAssigned'] as bool? ?? false,
        modelId: json['modelId'] as String?,
        modelName: json['modelName'] as String?,
        thumbnailUrl: json['thumbnailUrl'] as String?,
        isUserControlling: json['isUserControlling'] as bool? ?? false,
        isIncognito: json['isIncognito'] as bool? ?? false,
        isDesktop: json['isDesktop'] as bool? ?? false,
      );
}
