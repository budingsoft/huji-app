export interface TeapotMintRequest {
    batchNumber: number
    clayType: string
    firingTemp: number
    feature: number[]   // 512-d
    photoBase64: string
}
export interface TeapotMintResponse {
    tokenId: string
    txHash: string
    storageFeatureHash: string
    storagePhotoHash: string
}
export interface VerifyRequest { feature: number[] }
export interface VerifyHit {
    tokenId: string
    similarity: number
    craftsman: string
    craftsmanProfile: string
    batchNumber: number
    clayType: string
    firingTemp: number
    mintedAt: number
    currentOwner: string
}
export interface VerifyResponse {
    bestMatch?: VerifyHit
    tier: "exact" | "probable" | "weak" | "none"
}
