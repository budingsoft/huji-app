import http from "@ohos.net.http"
import type { TeapotMintRequest, TeapotMintResponse, VerifyRequest, VerifyResponse } from "./types"

const BASE = "http://localhost:5000"   // set to your deployed backend host

async function post<T, R>(path: string, body: T): Promise<R> {
    const req = http.createHttp()
    try {
        const res = await req.request(BASE + path, {
            method: http.RequestMethod.POST,
            header: { "Content-Type": "application/json" },
            extraData: JSON.stringify(body),
            connectTimeout: 15000, readTimeout: 30000,
        })
        if (res.responseCode !== 200) throw new Error(`HTTP ${res.responseCode}: ${res.result}`)
        return JSON.parse(res.result as string) as R
    } finally { req.destroy() }
}

export const ApiClient = {
    mint: (body: TeapotMintRequest) => post<TeapotMintRequest, TeapotMintResponse>("/api/craftsman/mint", body),
    verify: (body: VerifyRequest)   => post<VerifyRequest, VerifyResponse>("/api/verify", body),
}
