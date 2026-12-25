package com.kingatdhe.godseed.store;

import android.app.Activity;

import com.android.billingclient.api.AcknowledgePurchaseParams;
import com.android.billingclient.api.BillingClient;
import com.android.billingclient.api.BillingClient.BillingResponseCode;
import com.android.billingclient.api.BillingClient.ProductType;
import com.android.billingclient.api.BillingClientStateListener;
import com.android.billingclient.api.BillingFlowParams;
import com.android.billingclient.api.BillingResult;
import com.android.billingclient.api.ConsumeParams;
import com.android.billingclient.api.PendingPurchasesParams;
import com.android.billingclient.api.ProductDetails;
import com.android.billingclient.api.Purchase;
import com.android.billingclient.api.QueryProductDetailsParams;
import com.android.billingclient.api.QueryPurchasesParams;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;

/**
 * The "PlayStore" singleton that scripts/game/store.gd talks to: one-time products only. Signals:
 * products({id: price text}), purchases([{id, token, acknowledged}]) for what is paid, failed(code, message).
 * Code -100: the payment is pending (cash, a bank that has to confirm); it comes as `purchases` once it is paid.
 */
public class PlayStorePlugin extends GodotPlugin {
    private static final int PENDING = -100;
    private final Map<String, ProductDetails> details = new ConcurrentHashMap<>();
    private List<String> ids = Collections.emptyList();
    private BillingClient client;

    public PlayStorePlugin(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "PlayStore";
    }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new HashSet<>();
        s.add(new SignalInfo("products", String.class));
        s.add(new SignalInfo("purchases", String.class));
        s.add(new SignalInfo("failed", Integer.class, String.class));
        return s;
    }

    /** Connects to Google Play, asks for the prices of `list` (ids, comma-separated) and for what is paid already. */
    @UsedByGodot
    public void start(String list) {
        Activity a = getActivity();
        if (a == null || client != null) {
            return;
        }
        ids = Arrays.asList(list.split(","));
        client = BillingClient.newBuilder(a.getApplicationContext())
                .setListener(this::onBought)
                .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
                .enableAutoServiceReconnection()
                .build();
        client.startConnection(new BillingClientStateListener() {
            @Override
            public void onBillingSetupFinished(BillingResult r) {
                if (r.getResponseCode() == BillingResponseCode.OK) {
                    ask();
                    restore();
                } else {
                    fail(r);
                }
            }

            @Override
            public void onBillingServiceDisconnected() {
                // the client connects again by itself with the next call
            }
        });
    }

    private void ask() {
        List<QueryProductDetailsParams.Product> want = new ArrayList<>();
        for (String id : ids) {
            want.add(QueryProductDetailsParams.Product.newBuilder().setProductId(id).setProductType(ProductType.INAPP).build());
        }
        client.queryProductDetailsAsync(QueryProductDetailsParams.newBuilder().setProductList(want).build(), (r, found) -> {
            if (r.getResponseCode() != BillingResponseCode.OK) {
                fail(r);
                return;
            }
            JSONObject out = new JSONObject();
            for (ProductDetails d : found.getProductDetailsList()) {
                ProductDetails.OneTimePurchaseOfferDetails offer = d.getOneTimePurchaseOfferDetails();
                if (offer == null) {
                    continue;
                }
                details.put(d.getProductId(), d);
                try {
                    out.put(d.getProductId(), offer.getFormattedPrice());
                } catch (JSONException e) {
                    // a String key and value: cannot happen
                }
            }
            emitSignal("products", out.toString());
        });
    }

    /** Opens Google's payment sheet. */
    @UsedByGodot
    public void buy(String id) {
        Activity a = getActivity();
        ProductDetails d = details.get(id);
        if (a == null || client == null || d == null) {
            emitSignal("failed", BillingResponseCode.ITEM_UNAVAILABLE, "unknown product " + id);
            return;
        }
        BillingFlowParams p = BillingFlowParams.newBuilder()
                .setProductDetailsParamsList(Collections.singletonList(
                        BillingFlowParams.ProductDetailsParams.newBuilder().setProductDetails(d).build()))
                .build();
        a.runOnUiThread(() -> {
            BillingResult r = client.launchBillingFlow(a, p);
            if (r.getResponseCode() != BillingResponseCode.OK) {
                fail(r);
            }
        });
    }

    private void onBought(BillingResult r, List<Purchase> list) {
        if (r.getResponseCode() == BillingResponseCode.OK && list != null) {
            tell(list, true);
        } else if (r.getResponseCode() == BillingResponseCode.ITEM_ALREADY_OWNED) {
            restore();      // paid before and not delivered yet
        } else {
            fail(r);
        }
    }

    /** What is paid and not used up: again as `purchases`. */
    @UsedByGodot
    public void restore() {
        if (client == null) {
            return;
        }
        client.queryPurchasesAsync(QueryPurchasesParams.newBuilder().setProductType(ProductType.INAPP).build(), (r, list) -> {
            if (r.getResponseCode() == BillingResponseCode.OK) {
                tell(list, false);
            }
        });
    }

    private void tell(List<Purchase> list, boolean justNow) {
        JSONArray out = new JSONArray();
        boolean waits = false;
        for (Purchase p : list) {
            if (p.getPurchaseState() != Purchase.PurchaseState.PURCHASED) {
                waits = waits || p.getPurchaseState() == Purchase.PurchaseState.PENDING;
                continue;
            }
            for (String id : p.getProducts()) {
                try {
                    out.put(new JSONObject().put("id", id).put("token", p.getPurchaseToken()).put("acknowledged", p.isAcknowledged()));
                } catch (JSONException e) {
                    // Strings and a boolean: cannot happen
                }
            }
        }
        if (justNow && waits && out.length() == 0) {
            emitSignal("failed", PENDING, "pending");
            return;
        }
        emitSignal("purchases", out.toString());
    }

    /** Uses a purchase up: it can be bought again. */
    @UsedByGodot
    public void consume(String token) {
        if (client != null) {
            client.consumeAsync(ConsumeParams.newBuilder().setPurchaseToken(token).build(), (r, t) -> { });
        }
    }

    /** Tells Google that a purchase that is kept was delivered (else it is paid back after three days). */
    @UsedByGodot
    public void acknowledge(String token) {
        if (client != null) {
            client.acknowledgePurchase(AcknowledgePurchaseParams.newBuilder().setPurchaseToken(token).build(), r -> { });
        }
    }

    private void fail(BillingResult r) {
        emitSignal("failed", r.getResponseCode(), r.getDebugMessage());
    }
}
