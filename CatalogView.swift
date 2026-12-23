ForEach(record.photos) { photo in
    VStack(spacing: 4) {
        ZStack(alignment: .topTrailing) {
            if let uiImage = UIImage(data: photo.imageData) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 140, height: 140)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            Button {
                record.photos.removeAll { $0.id == photo.id }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, .red)
                    .padding(6)
            }
            .buttonStyle(.borderless)
        }
        Text(photo.tag.rawValue)
            .font(.caption)
            .foregroundColor(.secondary)
    }
}
